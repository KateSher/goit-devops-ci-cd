# Звичайна RDS: створюється, коли use_aurora = false.

resource "aws_db_parameter_group" "this" {
  count = var.use_aurora ? 0 : 1

  name_prefix = "${var.name}-"
  description = "Parameters for ${var.name}"
  family      = data.aws_rds_engine_version.this.parameter_group_family

  dynamic "parameter" {
    for_each = local.parameters

    content {
      name         = parameter.key
      value        = parameter.value.value
      apply_method = parameter.value.apply_method
    }
  }

  tags = var.tags

  # Групу не можна видалити, поки її використовує база.
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_db_instance" "this" {
  count = var.use_aurora ? 0 : 1

  identifier     = var.name
  engine         = local.engine
  engine_version = local.engine_version
  instance_class = local.instance_class
  multi_az       = var.multi_az

  db_name  = var.db_name
  username = var.username
  port     = local.port

  manage_master_user_password = var.manage_master_user_password ? true : null
  password_wo                 = var.manage_master_user_password ? null : var.password
  password_wo_version         = var.manage_master_user_password ? null : var.password_version

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = var.storage_type
  storage_encrypted     = var.storage_encrypted

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.this.id]
  parameter_group_name   = aws_db_parameter_group.this[0].name
  publicly_accessible    = var.publicly_accessible

  backup_retention_period   = var.backup_retention_period
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = local.final_snapshot_identifier
  deletion_protection       = var.deletion_protection
  apply_immediately         = var.apply_immediately

  tags = var.tags
}
