# 华为云一键开通（RDS + Redis + ECS）与后端部署

> 赛题②③：基于码道 + Terraform/CLI **快速开通 RDS、Redis 等云服务**，并把应用**部署到华为云**。
> **本配置未在真实账号 apply 验证**，flavor/镜像/字段以你所在区域控制台与 provider 文档为准。`apply` 会产生真实费用。

## 目录
```
huawei-deploy/
├─ terraform/
│  ├─ main.tf                  # VPC/安全组/RDS MySQL/DCS Redis/ECS/EIP
│  ├─ variables.tf
│  ├─ outputs.tf
│  └─ terraform.tfvars.example # 复制为 terraform.tfvars 填密钥
└─ deploy_backend.sh           # 在 ECS 上部署后端
```

## 步骤
### 1. 准备
- 华为云账号 AK/SK（"我的凭证"里创建）。
- 复制 `terraform.tfvars.example` → `terraform.tfvars`，填 AK/SK、密码、可用区、镜像ID、规格。

### 2. 开通（会产生费用）
```bash
cd huawei-deploy/terraform
terraform init
terraform validate      # 先校准字段/规格
terraform plan
terraform apply         # 确认后开通 RDS/Redis/ECS/EIP
```
成功后 `terraform output` 得到：ECS 公网IP、RDS 私网IP、Redis IP。

### 3. 建库
在 RDS 控制台/客户端创建数据库 `ict`（或 MySQL 里 `CREATE DATABASE ict;`）。

### 4. 部署后端到 ECS
把项目代码拷到 ECS 的 `/opt/ict-backend`（scp/git），然后在 ECS 上：
```bash
export DB_URL="mysql+pymysql://root:<db_password>@<rds_private_ip>:3306/ict?charset=utf8mb4"
export REDIS_URL="redis://:<redis_password>@<redis_ip>:6379/0"
bash deploy_backend.sh
```
访问 `http://<ECS公网IP>:8000/api/infra` 应显示：
- `db_backend=cloud-rds`
- `cache.backend=redis`

即说明已真实接上 RDS + Redis。

### 5. 前端/App 指向云端
- Web 演示页把接口基址改成 `http://<ECS公网IP>:8000`；
- 鸿蒙 App 后期把数据源切到该地址（现在 Mock）。

### 6. 演示完记得释放（省钱）
```bash
terraform destroy
```

## 说明 / 注意
- **安全**：`terraform.tfvars`、AK/SK、密码不要提交 Git；ECS 安全组 8000 端口演示后建议收紧。
- `rds_flavor`/`redis_flavor`/`ecs_image_id` 是**区域相关**的，示例值可能不可售，`terraform plan` 报错时到控制台查可售规格/镜像替换。
- 若某资源字段与 provider 版本不一致，按 `terraform validate` 报错调整（DCS/RDS/EIP 字段偶有差异）。
- 也可改用 `auto-deploy` 技能做 ECS 部署这一步（Terraform 只开 RDS/Redis 也可）。