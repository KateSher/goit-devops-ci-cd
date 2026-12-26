locals {
  # Для Aurora назва рушія відрізняється від звичайної RDS.
  aurora_engines = {
    postgres = "aurora-postgresql"
    mysql    = "aurora-mysql"
  }

  default_engine_versions = {
    postgres          = "17"
    mysql             = "8.4"
    aurora-postgresql = "17"
    aurora-mysql      = "8.0"
  }

  engine         = var.use_aurora ? local.aurora_engines[var.engine] : var.engine
  engine_version = coalesce(var.engine_version, local.default_engine_versions[local.engine])
  instance_class = coalesce(var.instance_class, var.use_aurora ? "db.t4g.medium" : "db.t4g.micro")
  port           = coalesce(var.port, var.engine == "postgres" ? 5432 : 3306)

  # Формули max_connections такі самі, як у стандартних групах AWS: ліміт залежить від пам'яті обраного класу.
  # Статичні параметри набувають чинності після перезавантаження, динамічні застосовуються одразу.
  # У MySQL немає log_statement та work_mem, тому використано параметри з тим самим призначенням.
  base_parameters = {
    postgres = {
      max_connections = { value = "LEAST({DBInstanceClassMemory/9531392},5000)", apply_method = "pending-reboot" }
      log_statement   = { value = "ddl", apply_method = "immediate" }
      work_mem        = { value = "8192", apply_method = "immediate" }
    }
    mysql = {
      max_connections  = { value = "{DBInstanceClassMemory/12582880}", apply_method = "immediate" }
      slow_query_log   = { value = "1", apply_method = "immediate" }
      sort_buffer_size = { value = "524288", apply_method = "immediate" }
    }
  }

  parameters = merge(local.base_parameters[var.engine], var.parameters)

  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final"
}

# Перевіряє, що така версія існує, і повертає родину параметрів, наприклад postgres17.
data "aws_rds_engine_version" "this" {
  engine  = local.engine
  version = local.engine_version
  latest  = true
}

resource "aws_db_subnet_group" "this" {
  name        = "${var.name}-subnet-group"
  description = "Subnets for ${var.name}"
  subnet_ids  = var.subnet_ids

  tags = var.tags
}

# Вихідні правила не потрібні: база лише відповідає на підключення.
resource "aws_security_group" "this" {
  name        = "${var.name}-sg"
  description = "Access to ${var.name}"
  vpc_id      = var.vpc_id

  dynamic "ingress" {
    for_each = length(var.allowed_cidr_blocks) + length(var.allowed_security_group_ids) > 0 ? [local.port] : []

    content {
      description     = "Database port"
      from_port       = ingress.value
      to_port         = ingress.value
      protocol        = "tcp"
      cidr_blocks     = var.allowed_cidr_blocks
      security_groups = var.allowed_security_group_ids
    }
  }

  tags = merge(var.tags, { Name = "${var.name}-sg" })
}
