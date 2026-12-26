# DevOps-інфраструктура для Django на AWS

Terraform розгортає в AWS повну інфраструктуру для Django: мережу, кластер Kubernetes, базу даних, реєстр образів, CI/CD та моніторинг. Після коміту зі змінами в папці `Django` Jenkins збирає новий образ, а Argo CD оновлює застосунок у кластері.

## Архітектура

```mermaid
flowchart TB
  dev["Розробник"] -->|"1. git push"| app[("goit-devops-ci-cd<br/>гілка final-project")]
  app -->|"2. новий коміт"| jenkins["Jenkins"]
  jenkins -->|"3. образ"| ecr[("Amazon ECR")]
  jenkins -->|"4. новий тег"| gitops[("goit-devops-gitops<br/>гілка final-project")]
  gitops -->|"5. новий тег"| argo["Argo CD"]
  argo -->|"6. оновлення"| django["Django<br/>2–6 подів, HPA"]
  ecr -->|"7. завантаження образу"| django
  user["Користувач"] -->|"HTTP"| lb["Load Balancer"] --> django
  django --> rds[("Amazon RDS<br/>PostgreSQL")]
  django -->|"метрики"| prom["Prometheus"] --> grafana["Grafana"]
  classDef eks fill:#fff3cd,stroke:#b58900,color:#222
  class jenkins,argo,django,prom,grafana eks
```

Жовтим позначено компоненти, які працюють у кластері EKS.

| Компонент | Призначення | Модуль |
|---|---|---|
| VPC | 3 публічні та 3 приватні підмережі в різних зонах доступності, Internet Gateway, NAT Gateway | `modules/vpc` |
| EKS | Кластер Kubernetes із двома вузлами `m7i-flex.large` у приватних підмережах, EBS CSI Driver, Metrics Server | `modules/eks` |
| RDS | База PostgreSQL. Змінна `db_use_aurora` замінює її кластером Aurora | `modules/rds` |
| ECR | Реєстр Docker-образів зі скануванням і незмінними тегами | `modules/ecr` |
| Jenkins | Збирання образу та запис нового тега в Git | `modules/jenkins` |
| Argo CD | Розгортання застосунку за станом Git | `modules/argo_cd` |
| Prometheus, Grafana | Збирання метрик і дашборд | `modules/monitoring` |
| S3, DynamoDB | Зберігання та блокування стану Terraform | `modules/s3-backend` |

## CI/CD

| Репозиторій | Вміст | Хто змінює |
|---|---|---|
| [goit-devops-ci-cd](https://github.com/KateSher/goit-devops-ci-cd/tree/final-project), гілка `final-project` | Terraform, код Django, `Jenkinsfile`, Helm-чарт | Розробник |
| [goit-devops-gitops](https://github.com/KateSher/goit-devops-gitops/tree/final-project), гілка `final-project` | Копія Helm-чарта, за якою Argo CD розгортає застосунок | Jenkins |

Окремий репозиторій потрібен, щоб Jenkins мав доступ на запис лише до чарта, а не до коду й Terraform.

1. Jenkins кожні дві хвилини перевіряє гілку `final-project`. Образ збирається, коли змінилася папка `Django`.
2. Kaniko збирає образ і завантажує його в ECR із тегом `v1.0.<номер збірки>-<SHA коміту>`.
3. Pipeline записує новий тег у `charts/django-app/values.yaml` GitOps-репозиторію.
4. Argo CD бачить зміну, запускає Job із міграціями бази й після його успішного завершення оновлює поди Django.

Адресу ECR, адресу бази та дозволені хости Terraform передає в Argo CD, тому в Git їх немає.

## Безпека

| Рівень | Налаштування |
|---|---|
| VPC | Вузли EKS і база розташовані в приватних підмережах без публічних адрес. Вихід в інтернет іде через NAT Gateway |
| Security Groups | База приймає підключення на порт 5432 лише від Security Group кластера |
| Доступ до кластера | Kubernetes API доступний лише з IP-адреси адміністратора. Jenkins, Argo CD, Prometheus і Grafana не мають публічних адрес і відкриваються через `kubectl port-forward` |
| IAM | Кластер, вузли, EBS CSI Driver та агент Jenkins мають окремі ролі. Агент може завантажувати образи лише в один репозиторій ECR |
| Паролі | Пароль бази зберігається в AWS Secrets Manager. Паролів і токенів немає ні в Git, ні в стані Terraform |
| Дані | Диск бази та стан Terraform зашифровано, з'єднання Django з базою використовує TLS |
| Поди Django | Працюють від непривілейованого користувача, без прав root |

## Моніторинг та автомасштабування

- **Prometheus** збирає метрики вузлів, контейнерів та об'єктів Kubernetes кожні 30 секунд.
- **Grafana** отримує джерело даних і дашборд «EKS та Django» автоматично під час встановлення. На ньому видно CPU та пам'ять вузлів і namespace, стан джерел метрик, кількість реплік Django та навантаження відносно порога HPA.
- **HPA** тримає від 2 до 6 подів Django і додає нові, коли середнє використання CPU перевищує 70% від запиту.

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
│   │   ├── values.yaml
│   │   ├── jenkins.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   └── outputs.tf
│   ├── argo_cd/
│   │   ├── values.yaml
│   │   ├── argo_cd.tf
│   │   ├── variables.tf
│   │   ├── providers.tf
│   │   ├── outputs.tf
│   │   └── charts/
│   │       ├── Chart.yaml
│   │       ├── values.yaml
│   │       └── templates/
│   │           ├── application.yaml
│   │           └── repository.yaml
│   └── monitoring/
│       ├── prometheus.tf
│       ├── prometheus-values.yaml
│       ├── grafana.tf
│       ├── grafana-values.yaml
│       ├── variables.tf
│       ├── providers.tf
│       ├── outputs.tf
│       └── dashboards/
│           └── final-project.json
├── charts/
│   └── django-app/
│       ├── Chart.yaml
│       ├── values.yaml
│       └── templates/
│           ├── configmap.yaml
│           ├── deployment.yaml
│           ├── hpa.yaml
│           ├── migrate-job.yaml
│           └── service.yaml
├── Django/
│   ├── app/
│   │   ├── config/
│   │   │   ├── __init__.py
│   │   │   ├── asgi.py
│   │   │   ├── settings.py
│   │   │   ├── urls.py
│   │   │   └── wsgi.py
│   │   ├── manage.py
│   │   └── requirements.txt
│   ├── .env.example
│   ├── .dockerignore
│   ├── Dockerfile
│   ├── Jenkinsfile
│   └── docker-compose.yaml
└── screenshots/
    ├── app.png
    ├── argocd-app.png
    ├── argocd.png
    ├── grafana.png
    ├── hpa.png
    ├── jenkins.png
    ├── monitoring.png
    ├── pipeline.png
    ├── prometheus.png
    ├── security.png
    └── update.png
```

## Передумови

- Terraform >= 1.11, AWS CLI v2, kubectl, Git.
- Профіль AWS CLI з правами адміністратора в акаунті.
- Токен GitHub (fine-grained) із дозволом `Contents: Read and write` лише для репозиторію `goit-devops-gitops`. Ним Jenkins записує новий тег образу.

Ресурси AWS оплачуються, поки існують. Видаліть їх після перевірки.

## Як розгорнути

### 1. Змінні

```bash
export AWS_PROFILE=devops
export AWS_REGION=eu-north-1
export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_eks_admin_cidr="$(curl -4fsS https://checkip.amazonaws.com)/32"
read -rsp "GitHub token: " TF_VAR_github_token && export TF_VAR_github_token
```

| Змінна | За замовчуванням | Опис |
|---|---|---|
| `eks_admin_cidr` | обов'язкова | Публічна IPv4-адреса адміністратора у форматі CIDR. Лише з неї доступний API кластера |
| `github_token` | обов'язкова | Токен GitHub із правом запису лише в GitOps-репозиторій |
| `aws_region` | `"eu-north-1"` | AWS-регіон для розгортання |
| `eks_version` | `"1.36"` | Версія Kubernetes зі стандартною підтримкою EKS |
| `app_repo_url` | `"https://github.com/KateSher/goit-devops-ci-cd.git"` | Репозиторій із кодом застосунку та Jenkinsfile |
| `app_repo_branch` | `"final-project"` | Гілка, зміни в якій запускають pipeline |
| `gitops_repo_url` | `"https://github.com/KateSher/goit-devops-gitops.git"` | Репозиторій із Helm-чартом, за яким стежить Argo CD |
| `gitops_branch` | `"final-project"` | Гілка GitOps-репозиторію: Jenkins записує в неї тег образу, Argo CD читає з неї чарт |
| `github_username` | `"KateSher"` | Користувач GitHub, від імені якого Jenkins оновлює тег образу |
| `db_use_aurora` | `false` | true створює кластер Aurora PostgreSQL, false створює звичайну RDS PostgreSQL |
| `db_engine_version` | `null` | Версія PostgreSQL. null означає версію за замовчуванням із модуля |
| `db_instance_class` | `null` | Клас інстансу бази. null означає клас за замовчуванням із модуля |
| `db_multi_az` | `false` | Відмовостійке розгортання бази у двох зонах доступності |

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

### 3. Інфраструктура

```bash
terraform apply
aws eks update-kubeconfig --region "$AWS_REGION" --name final-project-eks
```

Jenkins сам запускає першу збірку. Після неї Argo CD розгортає Django.

## Як перевірити

### Стан компонентів

```bash
kubectl get all -n jenkins
kubectl get all -n argocd
kubectl get all -n monitoring
kubectl get application -n argocd
kubectl get all -n django
```

### Вебінтерфейси

Кожна команда працює, поки відкритий її термінал.

| Сервіс | Команда | Адреса |
|---|---|---|
| Jenkins | `kubectl port-forward svc/jenkins 8080:8080 -n jenkins` | http://localhost:8080 |
| Argo CD | `kubectl port-forward svc/argocd-server 8081:443 -n argocd` | https://localhost:8081 |
| Grafana | `kubectl port-forward svc/grafana 3000:80 -n monitoring` | http://localhost:3000 |
| Prometheus | `kubectl port-forward svc/prometheus-server 9090:80 -n monitoring` | http://localhost:9090 |

Користувач Jenkins, Argo CD та Grafana: `admin`. Паролі виводять команди:

```bash
kubectl get secret jenkins -n jenkins -o jsonpath='{.data.jenkins-admin-password}' | base64 -d; echo
kubectl get secret argocd-initial-admin-secret -n argocd -o jsonpath='{.data.password}' | base64 -d; echo
kubectl get secret grafana -n monitoring -o jsonpath='{.data.admin-password}' | base64 -d; echo
```

Адреса застосунку:

```bash
kubectl get svc django-app -n django -o jsonpath='http://{.status.loadBalancer.ingress[0].hostname}'; echo
```

### CI/CD

Змініть текст сторінки в `Django/app/config/urls.py` і надішліть коміт у гілку `final-project`. Jenkins збере новий образ, Argo CD оновить застосунок, а на сторінці з'явиться нова версія.

### Автомасштабування

Навантаження створює тимчасовий под:

```bash
kubectl run load -n django --image=busybox:1.37 --restart=Never -- \
  sh -c 'while true; do wget -q -O /dev/null http://django-app; done'
kubectl get hpa django-app -n django --watch
```

За кілька хвилин кількість реплік зростає. Після видалення поду вона повертається до двох:

```bash
kubectl delete pod load -n django
```

## Локальний запуск

```bash
cd Django
cp .env.example .env   # вкажіть власні значення
docker compose up --build
```

Застосунок відкриється на http://localhost:8000 і працюватиме з PostgreSQL у контейнері.

## Як видалити ресурси

Спочатку видаляються Argo CD, Jenkins і моніторинг, щоб контролери кластера прибрали балансувальник і диски:

```bash
terraform destroy -target=module.argo_cd -target=module.jenkins -target=module.monitoring
```

Бакет зі станом також видаляється, тому перед повним видаленням стан повертається на локальний диск:

```bash
mv backend.tf backend.tf.disabled
terraform init -migrate-state
terraform destroy
mv backend.tf.disabled backend.tf
```

Для повторного розгортання почніть із бекенду (крок 2).

## Результати

| Перевірка | Результат |
|---|---|
| Розгортання | Terraform створив 56 ресурсів. Повторний план показує `No changes` |
| Застосунок | Argo CD має стан `Synced` і `Healthy`, Django працює з Amazon RDS |
| CI/CD | Після коміту сторінка оновилася приблизно за 3 хвилини без перерви в роботі |
| Моніторинг | Prometheus збирає метрики з 13 джерел, дашборд Grafana показує дані за всіма панелями |
| Автомасштабування | Під навантаженням HPA збільшив кількість подів Django з 2 до 3, і CPU залишився в межах порога 70% |
| Безпека | База не має публічної адреси, диск зашифровано, доступ дозволено лише від Security Group кластера |
| Видалення | `terraform destroy` видалив усі ресурси |

### Застосунок

![Вузли, стан Argo CD, поди Django та відповідь застосунку](screenshots/app.png)

### CI/CD

Pipeline в Jenkins:

![Кроки збірки образу та оновлення тега](screenshots/pipeline.png)

Застосунок в Argo CD:

![Дерево ресурсів django-app](screenshots/argocd-app.png)

Оновлення сторінки після коміту:

![Версія застосунку змінюється з v1.0.1 на v1.0.2](screenshots/update.png)

### Моніторинг та автомасштабування

![Дашборд EKS та Django у Grafana](screenshots/grafana.png)

![HPA та три поди Django під навантаженням](screenshots/hpa.png)

Кількість працюючих джерел метрик у Prometheus:

![Джерела метрик за групами, разом 13](screenshots/prometheus.png)

### База даних та образи

![Стан RDS, правило Security Group, теги образів та повторний план](screenshots/security.png)

### Компоненти в кластері

Namespace `jenkins`:

![Ресурси Jenkins](screenshots/jenkins.png)

Namespace `argocd`:

![Ресурси Argo CD](screenshots/argocd.png)

Namespace `monitoring`:

![Ресурси Prometheus і Grafana](screenshots/monitoring.png)
