# Тип бази даних

variable "name" {
  description = "Назва бази даних. Від неї утворюються назви всіх ресурсів модуля"
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,48}[a-z0-9]$", var.name)) && !strcontains(var.name, "--")
    error_message = "Дозволено малі латинські літери, цифри та одинарні дефіси, від 3 до 50 символів. Перша має бути літера."
  }
}

variable "use_aurora" {
  description = "true створює кластер Aurora, false створює один звичайний інстанс RDS"
  type        = bool
  default     = false
}

variable "engine" {
  description = "Рушій бази даних: postgres або mysql. Для Aurora модуль сам обирає aurora-postgresql чи aurora-mysql"
  type        = string
  default     = "postgres"

  validation {
    condition     = contains(["postgres", "mysql"], var.engine)
    error_message = "Підтримуються лише postgres та mysql."
  }
}

variable "engine_version" {
  description = "Версія рушія, наприклад 17 або 17.6. Якщо не вказано, модуль бере версію за замовчуванням для обраного типу БД"
  type        = string
  default     = null
}

variable "instance_class" {
  description = "Клас інстансу. Якщо не вказано: db.t4g.micro для RDS та db.t4g.medium для Aurora"
  type        = string
  default     = null

  validation {
    condition     = var.instance_class == null || can(regex("^db\\.", var.instance_class))
    error_message = "Клас інстансу має починатися з db., наприклад db.t4g.micro."
  }

  validation {
    condition     = !(var.use_aurora && can(regex("\\.(micro|small)$", var.instance_class)))
    error_message = "Aurora не працює на класах micro та small. Найменший варіант: db.t4g.medium."
  }
}

variable "multi_az" {
  description = "Відмовостійкість. Для RDS створює резервну копію інстансу в іншій зоні, для Aurora додає щонайменше одну репліку для читання"
  type        = bool
  default     = false
}

variable "aurora_reader_count" {
  description = "Кількість реплік для читання в кластері Aurora. Для звичайної RDS не використовується"
  type        = number
  default     = 0

  validation {
    condition     = var.aurora_reader_count >= 0 && var.aurora_reader_count <= 15 && floor(var.aurora_reader_count) == var.aurora_reader_count
    error_message = "Вкажіть ціле число від 0 до 15."
  }
}

# База даних та облікові дані

variable "db_name" {
  description = "Назва початкової бази даних"
  type        = string
  default     = "appdb"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9]{0,62}$", var.db_name))
    error_message = "Дозволено лише латинські літери та цифри, перша має бути літера."
  }
}

variable "username" {
  description = "Ім'я головного користувача бази даних"
  type        = string
  default     = "dbadmin"
}

variable "manage_master_user_password" {
  description = "true: пароль створює і зберігає AWS Secrets Manager. false: пароль передається у змінній password"
  type        = bool
  default     = true
}

variable "password" {
  description = "Пароль головного користувача. Потрібен лише коли manage_master_user_password = false. У стан Terraform не записується"
  type        = string
  default     = null
  sensitive   = true
  ephemeral   = true

  validation {
    condition     = var.manage_master_user_password || can(regex("^[^/@\" ]{8,41}$", var.password))
    error_message = "Вкажіть пароль від 8 до 41 символу без пробілів та символів / @ \"."
  }
}

variable "password_version" {
  description = "Номер версії пароля. Збільште його, щоб застосувати нове значення password"
  type        = number
  default     = 1
}

# Мережа

variable "vpc_id" {
  description = "Ідентифікатор VPC, у якій створюється Security Group"
  type        = string
}

variable "subnet_ids" {
  description = "Підмережі для DB Subnet Group, щонайменше у двох зонах доступності"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "Потрібно щонайменше дві підмережі в різних зонах доступності."
  }
}

variable "allowed_cidr_blocks" {
  description = "CIDR-блоки, з яких дозволено підключення до бази"
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for cidr in var.allowed_cidr_blocks : can(cidrnetmask(cidr)) && !endswith(cidr, "/0")])
    error_message = "Вкажіть коректні IPv4-блоки. Доступ з усього інтернету (0.0.0.0/0) заборонено."
  }
}

variable "allowed_security_group_ids" {
  description = "Security Groups, з яких дозволено підключення до бази"
  type        = list(string)
  default     = []
}

variable "port" {
  description = "Порт бази даних. Якщо не вказано: 5432 для PostgreSQL та 3306 для MySQL"
  type        = number
  default     = null
}

variable "publicly_accessible" {
  description = "Чи отримує база публічну адресу. Для true передайте в subnet_ids публічні підмережі"
  type        = bool
  default     = false
}

# Сховище та резервні копії

variable "allocated_storage" {
  description = "Розмір диска RDS у ГБ. Для Aurora не використовується, її сховище росте автоматично"
  type        = number
  default     = 20
}

variable "max_allocated_storage" {
  description = "Межа автоматичного збільшення диска RDS у ГБ. null вимикає автоматичне збільшення"
  type        = number
  default     = null
}

variable "storage_type" {
  description = "Тип диска RDS. Для Aurora не використовується"
  type        = string
  default     = "gp3"
}

variable "storage_encrypted" {
  description = "Шифрування даних на диску"
  type        = bool
  default     = true
}

variable "backup_retention_period" {
  description = "Скільки днів зберігати автоматичні резервні копії"
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_period >= 1 && var.backup_retention_period <= 35
    error_message = "Вкажіть значення від 1 до 35 днів."
  }
}

variable "skip_final_snapshot" {
  description = "true видаляє базу без фінального знімка"
  type        = bool
  default     = false
}

variable "deletion_protection" {
  description = "Захист від випадкового видалення бази"
  type        = bool
  default     = true
}

variable "apply_immediately" {
  description = "true застосовує зміни одразу, false чекає вікна обслуговування"
  type        = bool
  default     = false
}

# Параметри та теги

variable "parameters" {
  description = "Додаткові параметри Parameter Group. Доповнюють або замінюють базові параметри модуля. Для статичних параметрів вкажіть apply_method = \"pending-reboot\""
  type = map(object({
    value        = string
    apply_method = optional(string, "immediate")
  }))
  default = {}

  validation {
    condition     = alltrue([for p in values(var.parameters) : contains(["immediate", "pending-reboot"], p.apply_method)])
    error_message = "apply_method має бути immediate або pending-reboot."
  }
}

variable "tags" {
  description = "Теги для всіх ресурсів модуля"
  type        = map(string)
  default     = {}
}
