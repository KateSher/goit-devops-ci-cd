# Django на Amazon EKS

Terraform створює інфраструктуру в AWS, а Helm розгортає Django та PostgreSQL в Amazon EKS. Кластер використовує приватні підмережі VPC (`10.0.0.0/16`, три публічні та три приватні підмережі).

**Результат перевірки.** Django підключився до PostgreSQL. Service типу `LoadBalancer` отримав публічну адресу, застосунок відповів HTTP 200 за DNS-ім’ям балансувальника та за його публічною IP-адресою. Під навантаженням HPA збільшив кількість реплік з 2 до 6, а після завершення тесту повернув її до 2. Після перевірок інфраструктуру видалено. Скриншоти наведено в розділі «Результати виконання».

## Структура проєкту

```text
.
├── .gitignore
├── .terraform.lock.hcl
├── README.md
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
│   └── eks/
│       ├── eks.tf
│       ├── variables.tf
│       └── outputs.tf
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
    ├── terraform.png
    ├── cluster.png
    ├── svc.png
    ├── browser.png
    ├── hpa-up.png
    └── hpa-down.png
```

Файли стану Terraform, облікові дані AWS та секрети до репозиторію не входять.

## Компоненти

- `s3-backend`: зашифрований S3-бакет із версіюванням, заблокованим публічним доступом і DynamoDB-таблицею для блокування стану.
- `vpc`: VPC, підмережі у трьох зонах доступності, Internet Gateway, NAT Gateway, Elastic IP, таблиці маршрутизації. Підмережі мають теги для балансувальників Kubernetes.
- `ecr`: приватний репозиторій Docker-образів із перевіркою під час push, незмінними тегами та політикою доступу для поточного AWS-акаунта.
- `eks`: кластер Kubernetes зі стандартною підтримкою, одна керована група з одним вузлом `c7i-flex.large` у приватних підмережах, IAM-ролі та Metrics Server.
- `django-app`: Deployment з образом з ECR, Service типу LoadBalancer (за замовчуванням), ConfigMap з параметрами середовища, HPA (2–6 подів, цільове використання CPU 70%) та внутрішній PostgreSQL.

Django запускається через Gunicorn із вимкненим DEBUG. Для запиту на `/` застосунок виконує `SELECT 1` у PostgreSQL. Deployment отримує змінні середовища через `envFrom` із ConfigMap та Secret. Secret містить пароль PostgreSQL і секретний ключ Django. Їх не винесено в ConfigMap, щоб паролі не потрапляли в Git.

Service `django-app` приймає TCP-з'єднання на порту 80. Його `targetPort: http` відповідає іменованому порту 8000 контейнера Django. Окремий Service `django-app-db` типу `ClusterIP` надає доступ до PostgreSQL на порту 5432 всередині кластера.

PostgreSQL розгортається як один внутрішній Deployment з тимчасовим сховищем `emptyDir`. Дані втрачаються після видалення чи заміни пода БД. Для постійного зберігання даних потрібен PersistentVolume.

## Передумови

Ubuntu, Terraform >= 1.10 і < 2.0, AWS CLI v2, Docker, kubectl (версія в межах однієї мінорної версії EKS), Helm 3 або 4, OpenSSL, curl, getent. Налаштований профіль AWS CLI з доступом до EKS, EC2/VPC, IAM, ECR, S3, DynamoDB та, для публічного доступу, Elastic Load Balancing.

Розгортання споживає AWS-кредити або оплачується за тарифами AWS. EKS, EC2, NAT Gateway, балансувальник та публічні IPv4-адреси можуть нараховувати вартість, поки існують. Перевірте тариф і залишок кредитів перед створенням, не залишайте ресурси без використання.

## Розгортання

### 1. Підготовка та локальна перевірка

Команди виконуються з кореня проєкту. Виконуйте блоки в одній сесії Bash і зупиніться, якщо команда повертає помилку. Якщо Docker доступний без sudo, пропустіть sudo. Для перевірки Helm без облікових даних AWS достатньо виконати дві команди нижче.

```bash
helm lint charts/django-app --set-string image.repository=example.invalid/django
helm template django-app charts/django-app --namespace lesson-7 \
  --set-string image.repository=example.invalid/django \
  --show-only templates/service.yaml
```

Очікуваний результат шаблонізації містить `kind: Service`, `type: LoadBalancer`, `port: 80` і `targetPort: http`. Ця перевірка не створює ресурсів в AWS.

Для розгортання перевірте профіль, доступність типу вузла і конфігурацію проєкту.

```bash
set -o pipefail
export AWS_PROFILE=devops
export AWS_REGION=eu-north-1
export TF_VAR_aws_region="$AWS_REGION"
ADMIN_IP="$(curl -4fsS https://checkip.amazonaws.com)" && export TF_VAR_eks_admin_cidr="${ADMIN_IP:?}/32"

aws sts get-caller-identity
aws eks describe-cluster-versions --region "$AWS_REGION" \
  --cluster-versions 1.36 --output table

aws ec2 describe-instance-types --region "$AWS_REGION" \
  --filters Name=free-tier-eligible,Values=true Name=processor-info.supported-architecture,Values=x86_64 \
  --query 'InstanceTypes[].[InstanceType,VCpuInfo.DefaultVCpus,MemoryInfo.SizeInMiB]' \
  --output table
aws ec2 describe-instance-type-offerings --region "$AWS_REGION" \
  --location-type availability-zone \
  --filters Name=instance-type,Values=c7i-flex.large \
  --query 'InstanceTypeOfferings[].[InstanceType,Location]' --output table

terraform init -backend=false
terraform fmt -check -recursive
terraform validate
sudo docker build -t lesson-7-django:1.0.0 django/
```

Для вузла використовується `c7i-flex.large` (2 vCPU, 4 GiB RAM, x86_64): цей тип доступний для Free Tier і підтримується в усіх трьох зонах доступності `eu-north-1`. Належність до переліку Free Tier не гарантує відсутності витрат.

Якщо використовується інший AWS-профіль, змініть `AWS_PROFILE`. У разі зміни публічної IP-адреси потрібно оновити `TF_VAR_eks_admin_cidr` і виконати `terraform apply` для відновлення доступу до API. Приватний доступ для робочих вузлів увімкнено.

### 2. Створення S3-бекенду

Для першого запуску тимчасово вимикаємо віддалений backend, створюємо тільки ресурси для стану і переносимо стан у S3.

```bash
mv backend.tf backend.tf.disabled
terraform init
terraform plan -target=module.s3_backend
terraform apply -target=module.s3_backend
```

Після успішного створення отримайте ім’я бакета з Terraform. Параметр `-backend-config` передає його під час ініціалізації, тому в `backend.tf` ім’я бакета залишено закоментованим.

```bash
BUCKET="$(terraform output -raw s3_bucket_name)"
mv backend.tf.disabled backend.tf
terraform init -migrate-state -backend-config="bucket=$BUCKET" \
  -backend-config="region=$AWS_REGION"
terraform state list
```

На запит про перенесення стану введіть `yes`. Аргумент `-target` використовується лише на етапі початкового створення бекенду. Стан блокується через таблицю DynamoDB. Альтернатива в нових версіях Terraform — нативне блокування S3 (`use_lockfile = true`).

### 3. Розгортання VPC, ECR та EKS

```bash
terraform plan
terraform apply
terraform output

CLUSTER_NAME="$(terraform output -raw eks_cluster_name)"
ECR_URL="$(terraform output -raw ecr_repository_url)"

aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"
kubectl get nodes
kubectl get pods -n kube-system
kubectl top nodes
```

Переконайтеся, що робочий вузол має статус `Ready` і Metrics Server надає метрики. Створення кластера та вузла може тривати кілька хвилин. Метрики також з'являються не миттєво.

### 4. Завантаження Docker-образу в ECR

Образ, зібраний на першому етапі, позначається URL репозиторію з Terraform. Токен ECR отримується через AWS CLI, статичні ключі не потрібні.

```bash
set -o pipefail
REGISTRY="${ECR_URL%%/*}"
aws ecr get-login-password --region "$AWS_REGION" | \
  sudo docker login --username AWS --password-stdin "$REGISTRY"
sudo docker tag lesson-7-django:1.0.0 "$ECR_URL:1.0.0"
sudo docker push "$ECR_URL:1.0.0"
sudo docker logout "$REGISTRY"
aws ecr describe-images --repository-name lesson-7-ecr --region "$AWS_REGION" \
  --query 'imageDetails[].imageTags' --output table
```

У разі змін до образу використовуйте новий тег і передавайте відповідний `image.tag` у Helm.

### 5. Розгортання Helm-чарта

Створюємо окремий namespace та Secret із випадково згенерованими значеннями. Secret створюється один раз на розгортання і не зберігається в Git. Якщо Secret уже є, пропустіть команду його створення. Заміна пароля лише в Secret не змінить пароль в ініціалізованій БД.

```bash
kubectl create namespace lesson-7 --dry-run=client -o yaml | kubectl apply -f -
kubectl -n lesson-7 create secret generic django-app-secret \
  --from-literal=DJANGO_SECRET_KEY="$(openssl rand -hex 32)" \
  --from-literal=POSTGRES_PASSWORD="$(openssl rand -hex 24)"

helm upgrade --install django-app charts/django-app \
  --namespace lesson-7 \
  --set-string image.repository="$ECR_URL"

kubectl -n lesson-7 rollout status deployment/django-app-db --timeout=300s
kubectl -n lesson-7 rollout status deployment/django-app --timeout=300s
kubectl -n lesson-7 exec deployment/django-app -- python manage.py migrate --noinput
kubectl -n lesson-7 exec deployment/django-app -- python manage.py check
kubectl -n lesson-7 get pods,svc,hpa
```

### 5.1. Зовнішній доступ через LoadBalancer

У `charts/django-app/values.yaml` за замовчуванням задано `service.type: LoadBalancer`. Для такого Service вбудований контролер AWS створює публічний Classic Load Balancer у публічних підмережах. Анотація `aws-load-balancer-cross-zone-load-balancing-enabled` потрібна, бо балансувальник працює у трьох зонах доступності, а робочий вузол один.

Network Load Balancer не використовується, бо AWS обмежує його створення в цьому акаунті. Якщо NLB доступний, його можна ввімкнути анотацією `service.beta.kubernetes.io/aws-load-balancer-type: "nlb"` під час встановлення чарта.

Після встановлення Helm перевірте тип Service, його кінцеві точки та події.

```bash
kubectl -n lesson-7 get svc django-app
kubectl -n lesson-7 describe svc django-app
```

Якщо `EXTERNAL-IP` ще має значення `<pending>`, зачекайте хвилину та повторіть команду. Якщо значення не змінюється, перевірте блок `Events`.

AWS повертає DNS-ім’я балансувальника. Отримайте його та одну з відповідних публічних IPv4-адрес.

```bash
LB_HOST="$(kubectl -n lesson-7 get svc django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
LB_IP="$(getent ahostsv4 "$LB_HOST" | awk 'NR == 1 {print $1}')"
printf '%s\n' "$LB_HOST" "$LB_IP"
```

Якщо адреса порожня, дочекайтеся оновлення DNS та повторіть команди. Додайте обидва значення до дозволених хостів Django, щоб перевірити запити як за DNS-іменем, так і безпосередньо за IP.

```bash
helm upgrade django-app charts/django-app --namespace lesson-7 \
  --reuse-values \
  --set-string config.DJANGO_ALLOWED_HOSTS="localhost 127.0.0.1 django-app ${LB_HOST:?} ${LB_IP:?}"
kubectl -n lesson-7 rollout status deployment/django-app --timeout=300s
curl -fsS --retry 12 --retry-all-errors --retry-delay 10 -w '\nHTTP %{http_code}\n' "http://$LB_HOST/"
curl -fsS --retry 12 --retry-all-errors --retry-delay 10 -w '\nHTTP %{http_code}\n' "http://$LB_IP/"
```

Очікується HTTP 200 із текстом `Django is running on Kubernetes. PostgreSQL is connected.` Ту саму сторінку можна відкрити в браузері за адресою `http://<DNS-ім’я балансувальника>/`. IP-адреси балансувальника можуть змінюватися, тому для постійного доступу використовуйте DNS-ім’я.

### 5.2. Результат

Вивід `kubectl get svc` після розгортання в регіоні `eu-north-1` (після видалення інфраструктури адреса не працює):

```text
NAME         TYPE           CLUSTER-IP       EXTERNAL-IP                                                               PORT(S)
django-app   LoadBalancer   172.20.103.255   a4b43da6261634f51b4f6d073f1d5c79-2120612750.eu-north-1.elb.amazonaws.com   80:30368/TCP
```

Запити за DNS-ім’ям і за публічною IP-адресою `13.48.38.129` повернули однаковий результат.

```text
Django is running on Kubernetes. PostgreSQL is connected.
HTTP 200
```

### 6. Перевірка Helm, ConfigMap, ECR та HPA

```bash
helm list -n lesson-7
kubectl -n lesson-7 get deployment,pods,service,hpa
kubectl -n lesson-7 get configmap django-app-config -o yaml
kubectl -n lesson-7 exec deployment/django-app -- printenv POSTGRES_HOST POSTGRES_PORT POSTGRES_DB POSTGRES_USER
kubectl -n lesson-7 exec deployment/django-app -- python manage.py shell -c \
  "from django.db import connection; cursor = connection.cursor(); cursor.execute('SELECT current_database(), current_user'); print(connection.vendor, cursor.fetchone())"
kubectl -n lesson-7 top pods
kubectl -n lesson-7 describe hpa django-app
```

Для короткого тесту навантаження створюємо под, який надсилає HTTP-запити до внутрішнього Service. HPA обчислює використання CPU відносно `resources.requests.cpu`, а не загального CPU вузла.

```bash
kubectl -n lesson-7 run load-generator --image=busybox:1.37 --restart=Never -- \
  /bin/sh -c 'for i in 1 2 3 4 5 6 7 8; do while true; do wget -q -O /dev/null http://django-app/; done & done; wait'
kubectl -n lesson-7 get hpa -w
```

Дочекайтеся підвищення навантаження та збільшення кількості подів (не більше шести). Якщо метрики ще не доступні, перевірте `kubectl top pods -n lesson-7`. Завершіть спостереження через Ctrl+C, перевірте кількість подів і видаліть генератор навантаження.

```bash
kubectl -n lesson-7 get pods
kubectl -n lesson-7 delete pod load-generator --ignore-not-found
kubectl -n lesson-7 get hpa -w
```

Зменшення кількості реплік до двох може зайняти близько п'яти хвилин через стабілізацію HPA. Ctrl+C завершує спостереження.

```bash
kubectl -n lesson-7 get deployment,pods,hpa
```

### 7. Безпечне видалення інфраструктури

Спочатку видаляємо ресурси Kubernetes, щоб AWS видалив зовнішній балансувальник до знищення VPC і кластера.

```bash
BUCKET="$(terraform output -raw s3_bucket_name)"
VPC_ID="$(terraform output -raw vpc_id)"
kubectl -n lesson-7 delete pod load-generator --ignore-not-found
helm uninstall django-app --namespace lesson-7 --wait --timeout 10m
kubectl delete namespace lesson-7 --ignore-not-found

aws elbv2 describe-load-balancers --region "$AWS_REGION" \
  --query "LoadBalancers[?VpcId=='$VPC_ID'].[LoadBalancerArn,State.Code]" --output json
aws elb describe-load-balancers --region "$AWS_REGION" \
  --query "LoadBalancerDescriptions[?VPCId=='$VPC_ID'].LoadBalancerName" --output json
```

Обидва запити мають показати порожній список `[]`. За потреби дочекайтеся завершення видалення балансувальника. Лише після цього перенесіть Terraform-стан із S3 назад локально, тому що бакет і таблиця DynamoDB також видаляються.

```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform state list
```

Підтвердьте копіювання стану, ввівши `yes`. Перевірте список ресурсів (він не повинен бути порожнім до destroy).

```bash
terraform plan -destroy
terraform destroy
terraform state list
```

Після `Destroy complete!` команда `terraform state list` не повинна показувати ресурси. ECR видаляється разом з образами, S3 — разом із версіями стану. Перевірте, чи залишилися ресурси проєкту в AWS.

```bash
aws eks list-clusters --region "$AWS_REGION" --query "clusters[?@=='lesson-7-eks']"
aws ecr describe-repositories --region "$AWS_REGION" \
  --query "repositories[?repositoryName=='lesson-7-ecr'].repositoryName"
aws ec2 describe-nat-gateways --region "$AWS_REGION" \
  --filter Name=tag:Project,Values=lesson-7 \
  --query "NatGateways[?State!='deleted'].NatGatewayId"
aws ec2 describe-addresses --region "$AWS_REGION" \
  --filters Name=tag:Project,Values=lesson-7 --query 'Addresses[].AllocationId'
aws ec2 describe-vpcs --region "$AWS_REGION" \
  --filters Name=tag:Project,Values=lesson-7 --query 'Vpcs[].VpcId'
aws dynamodb list-tables --region "$AWS_REGION" \
  --query "TableNames[?@=='lesson-7-terraform-locks']"
aws s3api list-buckets --query "Buckets[?Name=='$BUCKET'].Name"
```

Очікувані результати — порожні списки `[]`. Перевірте також AWS Billing. Відновіть назву файлу бекенду та перевірте форматування.

```bash
mv backend.tf.disabled backend.tf
terraform fmt -check -recursive
```

Для повторного розгортання почніть з кроку 2. Не видаляйте локальний стан, доки не переконаєтеся, що всі ресурси знищено.

## Результати виконання

| Перевірка | Результат |
|---|---|
| Terraform | Створено S3-бекенд (5 ресурсів), VPC, ECR та EKS (29 ресурсів) |
| EKS | Kubernetes 1.36, один вузол `c7i-flex.large` у стані Ready |
| ECR | Образ Django з тегом `1.0.0` завантажено |
| Helm | Реліз `django-app` у стані deployed |
| Django та PostgreSQL | HTTP-відповідь за публічною адресою підтвердила підключення Django до БД |
| ConfigMap | Змінні середовища з ConfigMap доступні в контейнері Django через `envFrom` |
| LoadBalancer | Service типу `LoadBalancer` отримав публічну адресу. Застосунок відповідає HTTP 200 за DNS-ім’ям та IP-адресою |
| Metrics Server та HPA | Метрики доступні. Під навантаженням кількість реплік збільшилась з 2 до 6 (усі Running, без перезапусків). Після видалення генератора зменшилась до 2 |
| Видалення | Helm-реліз, namespace та інфраструктуру Terraform видалено. Перевірки EKS, NAT Gateway, Elastic IP, VPC та S3 не виявили залишків ресурсів проєкту |

Ціль HPA — 70% від запитаного CPU контейнерів. До тесту та після зняття навантаження використання становило 2%. Під час тесту досягало 228%. Зміна кількості реплік підтверджує роботу автоматичного масштабування подів у заданих межах.

### Створення кластера через Terraform

Номер AWS-акаунта на скриншоті приховано.

![Результат terraform apply, вузол і системні поди EKS](screenshots/terraform.png)

### Кластер, ECR, Helm та ConfigMap

![Вузол EKS, образ в ECR, Helm-реліз і ConfigMap](screenshots/cluster.png)

### Service типу LoadBalancer і публічний доступ

![Service з EXTERNAL-IP та відповіді HTTP 200](screenshots/svc.png)

![Застосунок у браузері за публічною адресою](screenshots/browser.png)

### Масштабування HPA

![Збільшення з 2 до 6 реплік під навантаженням](screenshots/hpa-up.png)

![Повернення до 2 реплік після зняття навантаження](screenshots/hpa-down.png)
