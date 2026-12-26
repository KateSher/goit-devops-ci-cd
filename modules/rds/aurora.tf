# Кластер Aurora: створюється, коли use_aurora = true.

resource "aws_rds_cluster_parameter_group" "this" {
  count = var.use_aurora ? 1 : 0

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

  # Групу не можна видалити, поки її використовує кластер.
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_rds_cluster" "this" {
  count = var.use_aurora ? 1 : 0

  cluster_identifier = var.name
  engine             = local.engine
  engine_version     = local.engine_version

  database_name   = var.db_name
  master_username = var.username
  port            = local.port

  manage_master_user_password = var.manage_master_user_password ? true : null
  master_password_wo          = var.manage_master_user_password ? null : var.password
  master_password_wo_version  = var.manage_master_user_password ? null : var.password_version

  storage_encrypted = var.storage_encrypted

  db_subnet_group_name            = aws_db_subnet_group.this.name
  vpc_security_group_ids          = [aws_security_group.this.id]
  db_cluster_parameter_group_name = aws_rds_cluster_parameter_group.this[0].name

  backup_retention_period   = var.backup_retention_period
  copy_tags_to_snapshot     = true
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = local.final_snapshot_identifier
  deletion_protection       = var.deletion_protection
  apply_immediately         = var.apply_immediately

  tags = var.tags
}

resource "aws_rds_cluster_instance" "writer" {
  count = var.use_aurora ? 1 : 0

  identifier           = "${var.name}-writer"
  cluster_identifier   = aws_rds_cluster.this[0].id
  engine               = aws_rds_cluster.this[0].engine
  instance_class       = local.instance_class
  db_subnet_group_name = aws_db_subnet_group.this.name
  publicly_accessible  = var.publicly_accessible
  promotion_tier       = 0
  apply_immediately    = var.apply_immediately

  tags = var.tags
}

resource "aws_rds_cluster_instance" "reader" {
  count = var.use_aurora ? max(var.aurora_reader_count, var.multi_az ? 1 : 0) : 0

  identifier           = "${var.name}-reader-${count.index + 1}"
  cluster_identifier   = aws_rds_cluster.this[0].id
  engine               = aws_rds_cluster.this[0].engine
  instance_class       = local.instance_class
  db_subnet_group_name = aws_db_subnet_group.this.name
  publicly_accessible  = var.publicly_accessible
  promotion_tier       = 1
  apply_immediately    = var.apply_immediately

  tags = var.tags

  # Перший інстанс кластера стає writer, тому репліки створюються після нього.
  depends_on = [aws_rds_cluster_instance.writer]
}
