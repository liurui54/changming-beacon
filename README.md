# 长明 Beacon · 无人值守设备智能预警系统

> 第十一届华为 ICT 大赛创新赛 · 赛题1：基于华为云产品打造 AI 创新应用

面向**无人值守设备**（空压机、风机、水泵等）的实时早期预警系统：不依赖人工设定固定阈值，按当前工况自学习每台设备每个参数的正常带，识别缓慢漂移，给出**健康度评分、参数级归因、越界倒计时与分级预警**，并延伸到剩余寿命（检修窗口）闭环。

## 功能一览

- **自学习动态基线**：先做工况折算（按负载扣除工况偏移）再按负载率分箱，P1–P99 正常带；趋势显著（R²≥0.3 且 |t|≥4）或连续 3 拍越界即**冻结基线学习**，防止缓慢劣化被吸收成「新正常」
- **健康度评分**：0–100 分，带内不扣分，按偏离幅度加权融合；只有持续越界（冻结）才计分，输出参数级归因
- **趋势预测**：最小二乘拟合 + R²/|t| 显著性门槛，外推「还有多久越过正常带 / 危险线」，噪声与负载波动不算趋势
- **四级告警**：观看 / 警告 / 预测越界 / 危险，融合动态基线、绝对阈值、趋势预测三重判据
- **剩余寿命**：健康度 EMA 平滑后外推到失效线（HI=40），回答「能否撑到下次检修」
- **演示页**：总览 / 详情 / 告警 / 处置 / 设置，支持多故障并发注入（纯前端，浏览器直接打开）
- **鸿蒙运维端**：HarmonyOS ArkTS 工程（未编译，需 DevEco Studio）
- **云上适配**：SQLAlchemy 多库（本地 SQLite / 云上 RDS MySQL），Redis 缓存（无 Redis 自动内存降级）

## 架构

```
采集（模拟器 / 真实传感器）→ FastAPI 后端
    ├── 工况折算 + 负载分箱 → 自学习基线（趋势显著即冻结）→ 健康度 → RUL → 趋势预测（显著性检验）→ 告警引擎
    ├── RDS(MySQL)  存样本    ← 环境变量 DB_URL
    └── Redis       缓存快照   ← 环境变量 REDIS_URL
            ↓ HTTP API
    Web 演示页 / HarmonyOS 运维端
```

## 快速开始（本地）

```bash
pip install -r requirements.txt
python -m uvicorn main:app --port 8000
# 打开 http://127.0.0.1:8000/ 看演示页；http://127.0.0.1:8000/api/infra 看数据层状态
```

离线自测：

```bash
python smoke_test.py   # 基线 + 健康度 + RUL + 告警 全链路
python test_web.py     # 接口逻辑
```

演示页也可以直接双击 `demo-site/index.html`（或 `webapp/index.html`）离线打开。

## 主要接口

| 方法 | 路径 | 说明 |
|------|------|------|
| GET | `/api/devices` | 设备与参数规格 |
| GET | `/api/snapshot` | 当前快照 + 正常带 |
| GET | `/api/health` | 健康度与归因 |
| GET | `/api/rul` | 剩余寿命 |
| GET | `/api/alarms` | 告警列表 |
| GET | `/api/predictions` | 趋势预测 |
| GET | `/api/history/{device}/{param}` | 历史序列 |
| GET | `/api/infra` | 数据层/缓存后端 |
| POST | `/api/fault/{device}/{param}` | 注入故障（演示） |
| POST | `/api/fault/{device}/{param}/clear` | 清除故障 |

## 上华为云（RDS + Redis + ECS）

```bash
cd huawei-deploy/terraform
cp terraform.tfvars.example terraform.tfvars   # 填入 AK/SK、区域、规格
terraform init && terraform validate && terraform plan
terraform apply
```

然后执行 `huawei-deploy/deploy_backend.sh`（详见 `huawei-deploy/terraform/README.md`）。
数据层切换只需两个环境变量：

```bash
export DB_URL="mysql+pymysql://user:pass@<RDS内网IP>:3306/ict?charset=utf8mb4"
export REDIS_URL="redis://:<密码>@<RedisIP>:6379/0"
```

验证：`curl http://<ECS公网IP>:8000/api/infra` 应显示 `db_backend=cloud-rds`、`cache.backend=redis`。

## 云上部署（华为云 AI 开发者空间，已实测）

在「华为云 AI 开发者空间」云主机上部署并已公网验证：

```bash
git clone https://github.com/liurui54/changming-beacon.git
cd changming-beacon
pip3 install fastapi uvicorn sqlalchemy numpy pymysql redis
setsid python3 -m uvicorn main:app --host 0.0.0.0 --port 8000 >/root/uvicorn.log 2>&1 </dev/null &
curl -s http://127.0.0.1:8000/api/infra
```

然后在「AI 开发者空间 → Tools → DevBridge」创建隧道、添加 8000 端口（设为匿名）并启动托管，即可获得公网入口
（本次实例：<https://obcaghfc-8000.devbridge-s2.hwtunnel.com/>，临时演示环境，隧道有效期 24 小时）。

> 数据层仍可用环境变量 `DB_URL` / `REDIS_URL` 切到华为云 RDS / DCS Redis；ECS + RDS + Redis 的 Terraform 编排见上节。

## 目录

```
main.py           FastAPI 服务（采集线程 + 全部接口）
config.py         设备/参数/阈值配置，DB_URL / REDIS_URL
sensors.py        模拟采集（负载工况波动 + 老化漂移 + 噪声）
baseline.py       自学习动态基线
health.py         健康度评分
rul.py            剩余寿命
predictor.py      趋势外推
alarm.py          告警引擎
database.py       SQLAlchemy 多库存储（SQLite / RDS）
cache.py          Redis 缓存（内存降级）
webapp/index.html Web 演示页
demo-site/        GitHub Pages 发布用演示页
app/              HarmonyOS ArkTS 工程（DevEco Studio 打开）
huawei-deploy/    Terraform（VPC/RDS/Redis/ECS/EIP）与部署脚本
smoke_test.py / test_web.py  离线验证
```

## 数据验证计划

- 真实数据：MetroPT-3（UCI 791，含 4 次真实漏气故障报告，CC BY 4.0）、C-MAPSS（NASA）
- 指标：检测准确率、误报率、漏报率、提前预警时长、RUL 误差，并与固定阈值方案对照

## 许可证

[MIT](LICENSE)
