# CI/CD для Django: Jenkins, Helm, Terraform та Argo CD

Terraform створює кластер Amazon EKS і встановлює в ньому Jenkins та Argo CD через Helm. Після кожного коміту в гілку `lesson-8-9` Jenkins збирає Docker-образ, завантажує його в Amazon ECR та оновлює тег у GitOps-репозиторії. Argo CD бачить зміну й сам оновлює застосунок у кластері.

## Схема CI/CD

```mermaid
flowchart LR
  dev["Розробник"] -->|"git push"| app[("goit-devops-ci-cd<br/>гілка lesson-8-9")]
  subgraph eks["Amazon EKS"]
    jenkins["Jenkins"] --> agent["Агент: Kaniko + Git"]
    argo["Argo CD"] -->|"синхронізація"| django["Django + PostgreSQL"]
  end
  app -->|"перевірка кожні 2 хв"| jenkins
  agent -->|"образ v1.0.N"| ecr[("Amazon ECR")]
  agent -->|"новий тег у values.yaml"| gitops[("goit-devops-gitops<br/>гілка main")]
  gitops -->|"перевірка щохвилини"| argo
  ecr -->|"завантаження образу"| django
  user["Користувач"] -->|"HTTP"| lb["Load Balancer"] --> django
```

| Репозиторій | Гілка | Вміст | Хто змінює |
|---|---|---|---|
| [goit-devops-ci-cd](https://github.com/KateSher/goit-devops-ci-cd/tree/lesson-8-9) | `lesson-8-9` | Код Django, `Jenkinsfile`, Terraform, Helm-чарт | Розробник |
| [goit-devops-gitops](https://github.com/KateSher/goit-devops-gitops) | `main` | Helm-чарт, за яким стежить Argo CD | Jenkins |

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
└── charts/
    └── django-app/
        ├── Chart.yaml
        ├── values.yaml
        └── templates/
            ├── deployment.yaml
            ├── service.yaml
            ├── configmap.yaml
            ├── hpa.yaml
            └── postgresql.yaml
```

Файли стану Terraform, облікові дані AWS, токен GitHub та паролі до репозиторію не входять.

## Компоненти

- `s3-backend`: зашифрований S3-бакет із версіюванням і таблиця DynamoDB для блокування стану.
- `vpc`: три публічні та три приватні підмережі, Internet Gateway, NAT Gateway.
- `ecr`: приватний репозиторій образів із незмінними тегами та скануванням під час завантаження.
- `eks`: кластер Kubernetes, два вузли `m7i-flex.large`, OIDC-провайдер, Metrics Server та EBS CSI Driver для постійних дисків.
- `jenkins`: Helm-реліз Jenkins, Secret із токеном GitHub та IAM-роль агентів. Налаштування, облікові дані й pipeline `django-ci-cd` описано в `values.yaml` (Configuration as Code), тому нічого не треба створювати вручну.
- `argo_cd`: Helm-реліз Argo CD і локальний чарт `charts/`, який створює Application та реєструє GitOps-репозиторій. Модуль також генерує паролі для Django та PostgreSQL.
- `django-app`: Deployment, Service типу LoadBalancer, ConfigMap, HPA (2–6 подів) та PostgreSQL. Міграції виконує init-контейнер. Тег образу застосунок показує на головній сторінці.

Pipeline у `Jenkinsfile` працює в тимчасовому поді з контейнерами Kaniko та Git:

1. **Build & Push Docker Image.** Kaniko збирає образ із `django/Dockerfile` і завантажує його в ECR з тегом `v1.0.<номер збірки>`.
2. **Update Chart Tag in Git.** Git-контейнер змінює `image.tag` у `charts/django-app/values.yaml` GitOps-репозиторію та надсилає коміт у `main`.

**Доступ і секрети**

- Агент отримує тимчасові права на запис лише в один ECR-репозиторій через ServiceAccount `jenkins-sa` (IRSA). Ключі AWS не використовуються.
- Токен GitHub і паролі передаються в кластер через write-only аргументи Terraform, тому в стан вони не записуються.
- Jenkins, Argo CD та API кластера доступні лише з IP-адреси адміністратора. Публічно відкрито тільки застосунок.

## Передумови

Terraform >= 1.11, AWS CLI v2, kubectl, Git. Налаштований профіль AWS CLI з доступом до EKS, EC2, VPC, IAM, ECR, S3, DynamoDB та Elastic Load Balancing.

Потрібні також:

- публічний репозиторій `goit-devops-gitops` з Helm-чартом у каталозі `charts/django-app` гілки `main`;
- fine-grained токен GitHub з доступом лише до цього репозиторію та дозволом `Contents: Read and write`.

EKS, EC2, NAT Gateway, балансувальники та диски оплачуються, поки існують. Видаліть їх після перевірки.

## Як застосувати Terraform

### 1. Змінні

```bash
export AWS_PROFILE=devops
export AWS_REGION=eu-north-1
export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_eks_admin_cidr="$(curl -4fsS https://checkip.amazonaws.com)/32"
```

Токен вводиться без відображення на екрані:

```bash
read -rsp "GitHub token: " TF_VAR_github_token && export TF_VAR_github_token
```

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

### 3. Інфраструктура, Jenkins та Argo CD

```bash
terraform plan
terraform apply

aws eks update-kubeconfig --region "$AWS_REGION" --name lesson-8-9-eks
kubectl get nodes
kubectl get pods -A
```

## Як перевірити Jenkins job

```bash
terraform output -raw jenkins_url
eval "$(terraform output -raw jenkins_admin_password)"
```

Увійдіть як `admin`. Pipeline `django-ci-cd` уже створено, перша збірка запускається автоматично протягом двох хвилин. Після неї перевірте образ в ECR і коміт у GitOps-репозиторії:

```bash
aws ecr describe-images --repository-name lesson-8-9-ecr --region "$AWS_REGION" \
  --query 'imageDetails[].imageTags' --output table
git ls-remote https://github.com/KateSher/goit-devops-gitops.git main
```

## Як побачити результат в Argo CD

```bash
terraform output -raw argo_cd_url
eval "$(terraform output -raw argo_cd_admin_password)"
```

Увійдіть як `admin`. Браузер попередить про самопідписаний сертифікат. Застосунок `django-app` має статуси `Synced` та `Healthy`. Те саме в терміналі:

```bash
kubectl -n argocd get application django-app
kubectl -n django get pods,svc,hpa
```

До завершення першої збірки поди очікують на образ, тому статус застосунку ще не `Healthy`.

Відкрийте застосунок за адресою балансувальника:

```bash
APP_HOST="$(kubectl -n django get svc django-app -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"
curl "http://$APP_HOST/"
```

### Перевірка повного циклу

Змініть код у каталозі `django/`, зробіть коміт і надішліть його в гілку `lesson-8-9`. Далі все відбувається без ручних дій: Jenkins збирає новий образ, оновлює тег, Argo CD розгортає нову версію, і на сторінці застосунку змінюється значення `Version`.

## Як видалити ресурси

Спочатку видаляються Argo CD та Jenkins, поки в кластері працюють контролери, які прибирають балансувальники й диски.

```bash
terraform destroy -target=module.argo_cd -target=module.jenkins

aws elb describe-load-balancers --region "$AWS_REGION" \
  --query 'LoadBalancerDescriptions[].LoadBalancerName' --output json
aws ec2 describe-volumes --region "$AWS_REGION" \
  --filters Name=status,Values=available --query 'Volumes[].VolumeId' --output json
```

Обидва списки мають бути порожніми. Бакет зі станом також видаляється, тому перед повним видаленням стан повертається на локальний диск:

```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform destroy
mv backend.tf.disabled backend.tf
```

Для повторного запуску почніть із бекенду (крок 2).
