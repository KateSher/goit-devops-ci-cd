# Terraform-модуль для баз даних: RDS та Aurora

Модуль `rds` створює базу даних PostgreSQL або MySQL в AWS. Прапор `use_aurora` визначає, що саме буде створено: звичайний інстанс RDS чи кластер Aurora. Subnet Group, Security Group і Parameter Group модуль створює в обох випадках.

Модуль підключено до проєкту з VPC, ECR, EKS, Jenkins та Argo CD. Базу можна розгорнути окремо або разом з усією інфраструктурою.

## Як працює модуль

```mermaid
flowchart TB
  input["module rds<br/>engine, instance_class, multi_az"] --> shared["Спільні ресурси<br/>Subnet Group, Security Group"]
  shared --> flag{"use_aurora"}
  flag -->|"false"| pg["Parameter Group"]
  flag -->|"true"| cpg["Cluster Parameter Group"]
  pg --> rds[("Інстанс RDS")]
  cpg --> cluster[("Кластер Aurora")]
  cluster --> writer["Writer"]
  cluster --> reader["Репліки для читання"]
  classDef option fill:#fff3cd,stroke:#b58900,color:#222
  class rds,cluster,writer,reader option
```

| Ресурс | `use_aurora = false` | `use_aurora = true` |
|---|---|---|
| База даних | `aws_db_instance` | `aws_rds_cluster` і `aws_rds_cluster_instance` (writer) |
| Репліки для читання | Немає | `aurora_reader_count` або одна, якщо `multi_az = true` |
| Parameter Group | `aws_db_parameter_group` | `aws_rds_cluster_parameter_group` |
| Subnet Group | `aws_db_subnet_group` | `aws_db_subnet_group` |
| Security Group | `aws_security_group` | `aws_security_group` |

## Приклад використання

Обов'язкові змінні: `name`, `vpc_id` та `subnet_ids`. Такий виклик створює PostgreSQL на звичайній RDS і відкриває до неї доступ із приватних підмереж:

```hcl
module "rds" {
  source = "./modules/rds"

  name                = "myapp-db"
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]
}
```

Щоб отримати кластер Aurora, достатньо додати `use_aurora = true`. Приклад із репліками та власними параметрами:

```hcl
module "rds" {
  source = "./modules/rds"

  name                = "myapp-db"
  use_aurora          = true
  engine              = "postgres"
  instance_class      = "db.r6g.large"
  aurora_reader_count = 2

  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  allowed_cidr_blocks = ["10.0.4.0/24", "10.0.5.0/24", "10.0.6.0/24"]

  parameters = {
    max_connections            = "300"
    log_min_duration_statement = "500"
  }
}
```

## Як змінити тип БД, рушій та клас інстансу

| Що змінити | Змінна модуля | Змінна проєкту | Приклад |
|---|---|---|---|
| Звичайна RDS або Aurora | `use_aurora` | `db_use_aurora` | `true` |
| PostgreSQL або MySQL | `engine` | `db_engine` | `"mysql"` |
| Версія рушія | `engine_version` | `db_engine_version` | `"16"` |
| Клас інстансу | `instance_class` | `db_instance_class` | `"db.t4g.large"` |
| Відмовостійкість | `multi_az` | `db_multi_az` | `true` |
| Параметри бази | `parameters` | | `{ work_mem = "16384" }` |

Рушій однаково називається `postgres` або `mysql` для обох типів БД: назву `aurora-postgresql` чи `aurora-mysql`, порт, версію та родину Parameter Group модуль визначає сам.

Змінні проєкту можна передати в командному рядку:

```bash
terraform plan -target=module.rds -var db_use_aurora=true -var db_engine=mysql
```

Зміна `use_aurora` або `engine` для наявної бази видаляє її та створює нову. Дані не переносяться, тому спершу зробіть знімок.

## Змінні модуля

### Тип бази даних

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `name` | `string` | обов'язкова | Назва бази даних. Від неї утворюються назви всіх ресурсів модуля |
| `use_aurora` | `bool` | `false` | true створює кластер Aurora, false створює один звичайний інстанс RDS |
| `engine` | `string` | `"postgres"` | Рушій бази даних: postgres або mysql. Для Aurora модуль сам обирає aurora-postgresql чи aurora-mysql |
| `engine_version` | `string` | `null` | Версія рушія, наприклад 17 або 17.6. Якщо не вказано, модуль бере версію за замовчуванням для обраного типу БД |
| `instance_class` | `string` | `null` | Клас інстансу. Якщо не вказано: db.t4g.micro для RDS та db.t4g.medium для Aurora |
| `multi_az` | `bool` | `false` | Відмовостійкість. Для RDS створює резервну копію інстансу в іншій зоні, для Aurora додає щонайменше одну репліку для читання |
| `aurora_reader_count` | `number` | `0` | Кількість реплік для читання в кластері Aurora. Для звичайної RDS не використовується |

Версії за замовчуванням: `17` для PostgreSQL та Aurora PostgreSQL, `8.4` для MySQL, `8.0` для Aurora MySQL.

### База даних та облікові дані

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `db_name` | `string` | `"appdb"` | Назва початкової бази даних |
| `username` | `string` | `"dbadmin"` | Ім'я головного користувача бази даних |
| `manage_master_user_password` | `bool` | `true` | true: пароль створює і зберігає AWS Secrets Manager. false: пароль передається у змінній password |
| `password` | `string` | `null` | Пароль головного користувача. Потрібен лише коли manage_master_user_password = false. У стан Terraform не записується |
| `password_version` | `number` | `1` | Номер версії пароля. Збільште його, щоб застосувати нове значення password |

### Мережа

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `vpc_id` | `string` | обов'язкова | Ідентифікатор VPC, у якій створюється Security Group |
| `subnet_ids` | `list(string)` | обов'язкова | Підмережі для DB Subnet Group, щонайменше у двох зонах доступності |
| `allowed_cidr_blocks` | `list(string)` | `[]` | CIDR-блоки, з яких дозволено підключення до бази |
| `allowed_security_group_ids` | `list(string)` | `[]` | Security Groups, з яких дозволено підключення до бази |
| `port` | `number` | `null` | Порт бази даних. Якщо не вказано: 5432 для PostgreSQL та 3306 для MySQL |
| `publicly_accessible` | `bool` | `false` | Чи отримує база публічну адресу. Для true передайте в subnet_ids публічні підмережі |

### Сховище та резервні копії

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `allocated_storage` | `number` | `20` | Розмір диска RDS у ГБ. Для Aurora не використовується, її сховище росте автоматично |
| `max_allocated_storage` | `number` | `null` | Межа автоматичного збільшення диска RDS у ГБ. null вимикає автоматичне збільшення |
| `storage_type` | `string` | `"gp3"` | Тип диска RDS. Для Aurora не використовується |
| `storage_encrypted` | `bool` | `true` | Шифрування даних на диску |
| `backup_retention_period` | `number` | `7` | Скільки днів зберігати автоматичні резервні копії |
| `skip_final_snapshot` | `bool` | `false` | true видаляє базу без фінального знімка |
| `deletion_protection` | `bool` | `true` | Захист від випадкового видалення бази |
| `apply_immediately` | `bool` | `false` | true застосовує зміни одразу, false чекає вікна обслуговування |

### Параметри та теги

| Змінна | Тип | За замовчуванням | Опис |
|---|---|---|---|
| `parameters` | `map(string)` | `{}` | Додаткові параметри Parameter Group. Доповнюють або замінюють базові параметри модуля |
| `tags` | `map(string)` | `{}` | Теги для всіх ресурсів модуля |

Базові параметри, які модуль задає завжди:

| PostgreSQL | MySQL | Призначення |
|---|---|---|
| `max_connections = 100` | `max_connections = 100` | Найбільша кількість підключень |
| `log_statement = ddl` | `slow_query_log = 1` | Журналювання запитів |
| `work_mem = 8192` (КБ) | `sort_buffer_size = 524288` (байт) | Пам'ять для сортування |

## Виводи модуля

| Вивід | Опис |
|---|---|
| `endpoint` | Адреса для читання та запису |
| `reader_endpoint` | Адреса для читання в кластері Aurora. Для звичайної RDS значення порожнє |
| `port` | Порт бази даних |
| `db_name` | Назва початкової бази даних |
| `username` | Ім'я головного користувача |
| `master_user_secret_arn` | ARN секрету з паролем у Secrets Manager. Порожнє, якщо пароль передано у змінній password |
| `engine` | Рушій бази даних |
| `engine_version` | Повна версія рушія, яку встановила AWS |
| `security_group_id` | Ідентифікатор Security Group бази даних |
| `subnet_group_name` | Назва DB Subnet Group |
| `parameter_group_name` | Назва Parameter Group |

## Безпека

- Пароль за замовчуванням створює та зберігає AWS Secrets Manager. Його немає ні в коді, ні в стані Terraform.
- База не має публічної адреси та приймає підключення лише з указаних CIDR-блоків або Security Groups. Доступ з `0.0.0.0/0` модуль відхиляє.
- Дані на диску зашифровано.
- За замовчуванням увімкнено захист від видалення та фінальний знімок. У `main.tf` їх вимкнено, щоб навчальну базу можна було швидко видалити.

## Структура проєкту

```text
.
├── .gitignore
├── .terraform.lock.hcl
├── README.md
├── Jenkinsfile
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
│   ├── ecr/
│   │   ├── ecr.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── eks/
│   │   ├── eks.tf
│   │   ├── aws_ebs_csi_driver.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── rds/
│   │   ├── rds.tf
│   │   ├── aurora.tf
│   │   ├── shared.tf
│   │   ├── variables.tf
│   │   └── outputs.tf
│   ├── jenkins/
│   │   ├── jenkins.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── values.yaml
│   │   └── outputs.tf
│   └── argo_cd/
│       ├── argo_cd.tf
│       ├── variables.tf
│       ├── providers.tf
│       ├── values.yaml
│       ├── outputs.tf
│       └── charts/
│           ├── Chart.yaml
│           ├── values.yaml
│           └── templates/
│               ├── application.yaml
│               └── repository.yaml
├── django/
│   ├── .dockerignore
│   ├── Dockerfile
│   ├── requirements.txt
│   ├── manage.py
│   └── config/
│       ├── __init__.py
│       ├── asgi.py
│       ├── settings.py
│       ├── urls.py
│       └── wsgi.py
├── charts/
│   └── django-app/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── deployment.yaml
│           ├── service.yaml
│           ├── configmap.yaml
│           ├── hpa.yaml
│           └── postgresql.yaml
└── screenshots/
    ├── plans.png
    ├── instance.png
    ├── parameters.png
    ├── security-group.png
    ├── subnet-group.png
    └── no-changes.png
```

## Передумови

Terraform >= 1.11, AWS CLI v2, kubectl, Git. Налаштований профіль AWS CLI з доступом до RDS, Secrets Manager, EC2, VPC, S3 та DynamoDB. Для всієї інфраструктури потрібен також доступ до EKS, IAM, ECR та Elastic Load Balancing.

Ресурси AWS оплачуються, поки існують. Видаліть їх після перевірки.

## Як запустити

### 1. Змінні

```bash
export AWS_PROFILE=devops
export AWS_REGION=eu-north-1
export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_eks_admin_cidr="$(curl -4fsS https://checkip.amazonaws.com)/32"
export TF_VAR_github_token=unused
```

Справжній токен GitHub потрібен лише для Jenkins, тобто для запуску всієї інфраструктури.

### 2. Бекенд для стану

Спочатку створюються бакет і таблиця з локальним станом, потім стан переноситься в S3.

```bash
mv backend.tf backend.tf.disabled
terraform init
terraform apply -target=module.s3_backend

BUCKET="$(terraform output -raw s3_bucket_name)"
mv backend.tf.disabled backend.tf
terraform init -migrate-state -backend-config="bucket=$BUCKET" \
  -backend-config="region=$AWS_REGION"
```

### 3. База даних

Terraform створить базу разом із VPC та приватними підмережами, від яких вона залежить:

```bash
terraform plan -target=module.rds
terraform apply -target=module.rds
```

Кластер Aurora запускається так само, з одним додатковим прапором:

```bash
terraform apply -target=module.rds -var db_use_aurora=true
```

На безкоштовному плані AWS доступна лише спрощена конфігурація Aurora, тому для запуску такого кластера потрібен платний план.

### 4. Уся інфраструктура

Крім бази, створюються EKS, ECR, Jenkins та Argo CD. Argo CD бере Helm-чарт із репозиторію [goit-devops-gitops](https://github.com/KateSher/goit-devops-gitops), а Jenkins оновлює в ньому тег образу. Для цього потрібен токен GitHub із дозволом `Contents: Read and write` на цей репозиторій.

```bash
read -rsp "GitHub token: " TF_VAR_github_token && export TF_VAR_github_token
terraform apply

aws eks update-kubeconfig --region "$AWS_REGION" --name lesson-db-module-eks
kubectl get pods -A
terraform output
```

## Як перевірити базу

Стан інстансу, версія та клас:

```bash
aws rds describe-db-instances --region "$AWS_REGION" --output table \
  --query 'DBInstances[].[DBInstanceIdentifier,Engine,EngineVersion,DBInstanceClass,DBInstanceStatus]'
```

Параметри, які задав модуль:

```bash
aws rds describe-db-parameters --region "$AWS_REGION" --output table --source user \
  --db-parameter-group-name "$(terraform output -raw db_parameter_group)" \
  --query 'Parameters[].[ParameterName,ParameterValue]'
```

Для Aurora використовуйте команди `describe-db-clusters` та `describe-db-cluster-parameters`.

Адреса бази, логін і пароль:

```bash
terraform output -raw db_endpoint
eval "$(terraform output -raw db_credentials)"
```

База розташована в приватних підмережах, тому підключитися до неї можна лише зсередини VPC, наприклад з подів EKS.

## Як видалити ресурси

Якщо розгорнуто всю інфраструктуру, спочатку видаліть Argo CD та Jenkins, щоб контролери кластера прибрали балансувальники й диски:

```bash
terraform destroy -target=module.argo_cd -target=module.jenkins
```

Бакет зі станом також видаляється, тому перед повним видаленням стан повертається на локальний диск:

```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform destroy
mv backend.tf.disabled backend.tf
```

Для повторного запуску почніть із бекенду (крок 2).

## Результати виконання

| Перевірка | Результат |
|---|---|
| Вибір типу БД | `terraform plan` для чотирьох варіантів: 8 ресурсів для RDS, 9 для Aurora. Родину Parameter Group модуль визначив сам |
| Звичайна RDS | Розгорнуто PostgreSQL 17.9 на `db.t4g.micro`: статус `available`, диск зашифровано, публічної адреси немає |
| Aurora | План містить кластер, writer, Cluster Parameter Group, Subnet Group та Security Group |
| Parameter Group | `max_connections`, `log_statement` та `work_mem` застосовано, статус `in-sync` |
| Security Group | Порт 5432 відкрито лише для трьох приватних підмереж |
| Subnet Group | Три підмережі в різних зонах доступності, статус `Complete` |
| Повторний запуск | `No changes`: інфраструктура відповідає коду |
| Видалення | `terraform destroy` видалив усі 13 ресурсів: 8 для бази та мережі, 5 для бекенду стану |

### Чотири варіанти бази

![Плани Terraform для RDS та Aurora з PostgreSQL і MySQL](screenshots/plans.png)

### Інстанс RDS

![Інстанс django-db: PostgreSQL 17.9, available, in-sync](screenshots/instance.png)

### Parameter Group

![Параметри log_statement, max_connections та work_mem](screenshots/parameters.png)

### Security Group та Subnet Group

![Порт 5432 для трьох приватних підмереж](screenshots/security-group.png)

![Subnet Group із трьома підмережами](screenshots/subnet-group.png)

### Повторний план

![Terraform не знаходить змін](screenshots/no-changes.png)
