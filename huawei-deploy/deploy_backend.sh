#!/bin/bash
# 在华为云 ECS 上部署后端。使用前先 export DB_URL / REDIS_URL
set -e
APP_DIR="${APP_DIR:-/opt/ict-backend}"

echo "[1/4] 检查代码目录：$APP_DIR"
if [ ! -f "$APP_DIR/main.py" ]; then
  echo "未找到 $APP_DIR/main.py，请先把项目代码拷到 $APP_DIR"; exit 1
fi

echo "[2/4] 安装依赖"
python3 -m pip install -r "$APP_DIR/requirements.txt" -i https://pypi.tuna.tsinghua.edu.cn/simple

echo "[3/4] 检查环境变量"
: "${DB_URL:?请先 export DB_URL=mysql+pymysql://...}"
: "${REDIS_URL:?请先 export REDIS_URL=redis://...}"
echo "DB_URL=$DB_URL"
echo "REDIS_URL=$REDIS_URL"

echo "[4/4] 启动（uvicorn，后台）"
cd "$APP_DIR"
pkill -f "uvicorn main:app" 2>/dev/null || true
nohup python3 -m uvicorn main:app --host 0.0.0.0 --port 8000 > app.log 2>&1 &
sleep 2
echo "已启动。验证：curl http://127.0.0.1:8000/api/infra"
tail -n 20 app.log 2>/dev/null || true