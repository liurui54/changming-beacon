# 说明：本配置为华为云 IoT 无关，纯"码道自建 RDS/Redis/ECS"骨架。
# 未在真实账号 apply 验证；flavor/镜像ID/字段可能随区域与 provider 版本不同，apply 前务必 terraform validate && terraform plan 校准。
terraform {
  required_providers {
    huaweicloud = { source = "huaweicloud/huaweicloud", version = ">= 1.60.0" }
  }
}

provider "huaweicloud" {
  region     = var.region
  access_key = var.ak
  secret_key = var.sk
}

# ===== 网络 =====
resource "huaweicloud_vpc" "vpc" {
  name = "${var.prefix}-vpc"
  cidr = "192.168.0.0/16"
}

resource "huaweicloud_vpc_subnet" "subnet" {
  name       = "${var.prefix}-subnet"
  vpc_id     = huaweicloud_vpc.vpc.id
  cidr       = "192.168.1.0/24"
  gateway_ip = "192.168.1.1"
}

resource "huaweicloud_networking_secgroup" "sg" {
  name = "${var.prefix}-sg"
}

resource "huaweicloud_networking_secgroup_rule" "ssh" {
  security_group_id = huaweicloud_networking_secgroup.sg.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 22
  port_range_max    = 22
  remote_ip_prefix  = "0.0.0.0/0"
}

resource "huaweicloud_networking_secgroup_rule" "app" {
  security_group_id = huaweicloud_networking_secgroup.sg.id
  direction         = "ingress"
  ethertype         = "IPv4"
  protocol          = "tcp"
  port_range_min    = 8000
  port_range_max    = 8000
  remote_ip_prefix  = "0.0.0.0/0"
}

# ===== RDS MySQL（替代本地 SQLite）=====
resource "huaweicloud_rds_instance" "mysql" {
  name              = "${var.prefix}-mysql"
  flavor            = var.rds_flavor
  vpc_id            = huaweicloud_vpc.vpc.id
  subnet_id         = huaweicloud_vpc_subnet.subnet.id
  security_group_id = huaweicloud_networking_secgroup.sg.id
  availability_zone = var.availability_zone

  db {
    type     = "MySQL"
    version  = var.rds_version
    password = var.db_password
  }

  volume {
    type = "CLOUDSSD"
    size = var.rds_volume_size
  }
}

# ===== DCS Redis（缓存/快照）=====
resource "huaweicloud_dcs_instance" "redis" {
  name               = "${var.prefix}-redis"
  engine             = "Redis"
  engine_version     = var.redis_version
  capacity           = var.redis_capacity
  flavor             = var.redis_flavor
  availability_zones = [var.availability_zone]
  vpc_id             = huaweicloud_vpc.vpc.id
  subnet_id          = huaweicloud_vpc_subnet.subnet.id
  security_group_id  = huaweicloud_networking_secgroup.sg.id
  password           = var.redis_password
}

# ===== ECS（跑 FastAPI 后端）=====
resource "huaweicloud_compute_instance" "ecs" {
  name              = "${var.prefix}-ecs"
  image_id          = var.ecs_image_id
  flavor            = var.ecs_flavor
  availability_zone = var.availability_zone
  security_groups   = [huaweicloud_networking_secgroup.sg.name]
  admin_pass        = var.ecs_password

  network {
    uuid = huaweicloud_vpc_subnet.subnet.id
  }
}

# ===== 公网 EIP（便于 SSH 与外部访问演示）=====
resource "huaweicloud_vpc_eip" "eip" {
  publicip {
    type = "5_bgp"
  }
  bandwidth {
    name        = "${var.prefix}-bw"
    size        = 5
    charge_mode = "traffic"
  }
}

resource "huaweicloud_compute_eip_associate" "assoc" {
  public_ip   = huaweicloud_vpc_eip.eip.address
  instance_id = huaweicloud_compute_instance.ecs.id
}