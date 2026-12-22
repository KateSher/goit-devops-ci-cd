# Lesson 5 — AWS infrastructure with Terraform

Проєкт створює інфраструктуру в AWS (регіон за замовчуванням — `us-west-2`) за допомогою Terraform: віддалене сховище стану з блокуванням, мережу VPC і приватний реєстр Docker-образів ECR.

## Структура проєкту

```text
lesson-5/
├── main.tf
├── backend.tf
├── outputs.tf
├── modules/
│   ├── s3-backend/
│   │   ├── s3.tf
│   │   ├── dynamodb.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── vpc/
│   │   ├── vpc.tf
│   │   ├── routes.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   └── ecr/
│       ├── ecr.tf
│       ├── variables.tf
│       └── outputs.tf
├── .gitignore
├── .terraform.lock.hcl
└── README.md
```

`main.tf` підключає три модулі та задає їх параметри, `backend.tf` налаштовує зберігання стану в S3, а `outputs.tf` виводить відомості про створені ресурси.

## Модулі

### s3-backend

- S3-бакет для файлу `lesson-5/terraform.tfstate` із версіюванням, шифруванням AES-256 і заблокованим публічним доступом. Назва формується автоматично з ідентифікатора AWS-акаунта.
- DynamoDB-таблиця `terraform-locks` із ключем `LockID` типу String та оплатою за запити (`PAY_PER_REQUEST`). Вона забезпечує блокування стану під час операцій Terraform.
- Вихідні дані: назва й URL бакета, назва DynamoDB-таблиці.

### vpc

VPC `lesson-5-vpc` має CIDR `10.0.0.0/16` і шість підмереж у трьох зонах доступності. Назви зон формуються з вибраного регіону та суфіксів `a`, `b`, `c`; нижче наведені значення для регіону за замовчуванням.

| Зона | Публічна підмережа | Приватна підмережа |
| --- | --- | --- |
| us-west-2a | 10.0.1.0/24 | 10.0.4.0/24 |
| us-west-2b | 10.0.2.0/24 | 10.0.5.0/24 |
| us-west-2c | 10.0.3.0/24 | 10.0.6.0/24 |

Для публічних підмереж маршрут за замовчуванням веде до Internet Gateway, для приватних — до NAT Gateway у першій публічній підмережі. NAT Gateway використовує Elastic IP. Кожна підмережа пов'язана з відповідною таблицею маршрутів.

Один NAT Gateway зменшує витрати навчальної інфраструктури, але не забезпечує відмовостійкість між зонами. Вихідні дані: ID VPC, підмереж, Internet Gateway та NAT Gateway.

### ecr

Приватний репозиторій `lesson-5-ecr` з автоматичним скануванням образів при завантаженні та політикою push/pull для поточного AWS-акаунта. Для автентифікації Docker в ECR користувачу додатково потрібен IAM-дозвіл `ecr:GetAuthorizationToken`. Вихідні дані: URL репозиторію.

## Передумови

- Terraform 1.10 або новіший (версія 1.x з підтримкою DynamoDB-блокування S3); для цього проєкту можна використовувати 1.13.5.
- AWS CLI v2 та налаштована автентифікація з дозволами на керування S3, DynamoDB, VPC (включно з NAT/Elastic IP) та ECR.
- Усі команди виконуються з кореневої папки проєкту. Використовуйте той самий AWS-акаунт і профіль протягом усього циклу розгортання та видалення.

```bash
terraform -version
aws --version
aws sts get-caller-identity
```

Не додавайте ключі AWS, файли стану чи локальні параметри бекенду до Git. Файл `.terraform.lock.hcl` зберігає обрану версію провайдера.

## Вибір регіону

За замовчуванням використовується Oregon (`us-west-2`). Для AWS-акаунта з обмеженням доступного регіону можна задати інше значення змінної `aws_region`, наприклад Stockholm (`eu-north-1`):

```bash
export TF_VAR_aws_region=eu-north-1
```

Під час виконання всіх команд, зокрема видалення ресурсів, використовуйте один і той самий регіон. Якщо змінна не задана, використовується значення за замовчуванням:

```bash
export TF_VAR_aws_region="${TF_VAR_aws_region:-us-west-2}"
```

Для обраного регіону перевірте наявність зон з суфіксами `a`, `b`, `c`:

```bash
aws ec2 describe-availability-zones --region "$TF_VAR_aws_region" --query 'AvailabilityZones[].ZoneName' --output text
```

## Ініціалізація і розгортання

### 1. Створення сховища стану

Для першого запуску S3-бакета і DynamoDB-таблиці ще не існує, тому спочатку тимчасово відключаємо віддалений бекенд та використовуємо локальний стан.

```bash
mv backend.tf backend.tf.disabled
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -target=module.s3_backend
terraform apply -target=module.s3_backend
```

На запит підтвердження введіть `yes`, якщо план створює лише ресурси модуля `s3_backend`. Попередження про цільове застосування є очікуваним на цьому початковому етапі.

### 2. Перенесення стану в S3

```bash
BUCKET_NAME=$(terraform output -raw s3_bucket_name)
mv backend.tf.disabled backend.tf
terraform init -migrate-state -backend-config="bucket=$BUCKET_NAME" -backend-config="region=$TF_VAR_aws_region"
```

Підтвердьте перенесення стану (`yes`). Назва бакета і вибраний регіон передаються через параметри ініціалізації, оскільки конфігурація бекенду не може використовувати значення ресурсів, модулів чи змінних.

DynamoDB-блокування є обов'язковою частиною цієї конфігурації. Terraform може показати попередження про застарілий параметр `dynamodb_table`.

### 3. Створення VPC та ECR

```bash
terraform plan
terraform apply
```

Перевірте план і введіть `yes`, щоб створити решту інфраструктури. NAT Gateway і Elastic IP можуть спричиняти витрати. Після перевірки видаліть усі ресурси.

## Перевірка

```bash
terraform output
terraform state list
terraform plan
```

Очікуваний результат: VPC із трьома публічними та трьома приватними підмережами, два шлюзи, таблиці маршрутів, ECR-репозиторій і сховище стану. Повторний план за відсутності змін має показати `No changes`.

Перевірка стану в S3 і таблиці DynamoDB:

```bash
BUCKET_NAME=$(terraform output -raw s3_bucket_name)
aws s3api head-object --bucket "$BUCKET_NAME" --key lesson-5/terraform.tfstate --region "$TF_VAR_aws_region" --query '{VersionId:VersionId,Encryption:ServerSideEncryption}'
aws dynamodb describe-table --table-name terraform-locks --region "$TF_VAR_aws_region" --query 'Table.{Name:TableName,Status:TableStatus,Keys:KeySchema}'
aws ecr describe-repositories --repository-names lesson-5-ecr --region "$TF_VAR_aws_region" --query 'repositories[0].{URL:repositoryUri,ScanOnPush:imageScanningConfiguration.scanOnPush}'
```

## Видалення ресурсів

Оскільки S3-бакет і DynamoDB-таблиця керуються цим самим проєктом, перед видаленням усієї інфраструктури необхідно перенести стан назад у локальний бекенд.

```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform state list
```

Підтвердьте копіювання стану в локальний бекенд (`yes`). Переконайтеся, що список стану містить ресурси всіх трьох модулів, і лише після цього виконайте:

```bash
terraform destroy
```

Перевірте план видалення і підтвердьте його введенням `yes`. Навчальний S3-бакет має `force_destroy = true`, тому під час видалення буде видалено також усі версії його файлів стану. Не використовуйте його для інших проєктів. Якщо в ECR були завантажені образи, їх необхідно видалити перед знищенням репозиторію.

Після успішного видалення перевірте, що стан порожній, і відновіть конфігурацію:

```bash
terraform state list
mv backend.tf.disabled backend.tf
terraform fmt -check -recursive
```

У разі помилки видалення не видаляйте вручну файли стану: усуньте причину і повторіть `terraform destroy` з локальним бекендом.

Після повного видалення для нового розгортання повторіть кроки 1–3. Якщо інфраструктура ще існує, не створюйте нове сховище стану; підключіться до наявного бекенду з тією самою назвою S3-бакета та регіоном, не створюючи новий стан.
