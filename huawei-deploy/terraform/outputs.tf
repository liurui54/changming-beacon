output "ecs_public_ip" {
  value = huaweicloud_vpc_eip.eip.address
}
output "rds_private_ip" {
  value = try(huaweicloud_rds_instance.mysql.private_ips[0], "见控制台")
}
output "redis_ip" {
  value = try(huaweicloud_dcs_instance.redis.ip, "见控制台")
}
output "db_url_hint" {
  value = "mysql+pymysql://root:<db_password>@<rds_private_ip>:3306/ict?charset=utf8mb4  （先在 RDS 建库 ict）"
}
output "redis_url_hint" {
  value = "redis://:<redis_password>@<redis_ip>:6379/0"
}
output "ecs_app_url" {
  value = "http://${huaweicloud_vpc_eip.eip.address}:8000"
}