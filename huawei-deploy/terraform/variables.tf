variable "region" {
  type    = string
  default = "cn-north-4"
}
variable "ak" { type = string }
variable "sk" {
  type      = string
  sensitive = true
}
variable "prefix" {
  type    = string
  default = "ict"
}
variable "availability_zone" {
  type        = string
  description = "可用区，如 cn-north-4a；请按控制台实际可用区填"
  default     = "cn-north-4a"
}

# 数据库/缓存/服务器密码（示例文件里留空，apply 时填）
variable "db_password" {
  type      = string
  sensitive = true
}
variable "redis_password" {
  type      = string
  sensitive = true
}
variable "ecs_password" {
  type      = string
  sensitive = true
}

# 规格：以控制台/region 可售规格为准
variable "rds_flavor" {
  type    = string
  default = "rds.mysql.n1.large.2"
}
variable "rds_version" {
  type    = string
  default = "8.0"
}
variable "rds_volume_size" {
  type    = number
  default = 40
}
variable "redis_flavor" {
  type    = string
  default = "redis.ha.xu1.large.r2.1"
}
variable "redis_version" {
  type    = string
  default = "5.0"
}
variable "redis_capacity" {
  type    = number
  default = 1
}
variable "ecs_flavor" {
  type    = string
  default = "s6.large.2"
}
variable "ecs_image_id" {
  type        = string
  description = "ECS 镜像 ID（如 Ubuntu 22.04），请按 region 填"
}