#!/usr/bin/env bash
# 在 VM 内执行：bash infra-up.sh
# 作用：检查 docker → 起 Qdrant / MinIO / RocketMQ → 自检端口
set -e

cd "$(dirname "$0")"

echo "== 1/4 检查 docker =="
if ! command -v docker >/dev/null 2>&1; then
  echo "未安装 docker，正在安装（需要联网，若无外网请跳过这里手工装）"
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get update -y && sudo apt-get install -y docker.io docker-compose-v2
  elif command -v yum >/dev/null 2>&1; then
    sudo yum install -y docker docker-compose-plugin
    sudo systemctl enable --now docker
  fi
fi
docker version >/dev/null 2>&1 || { echo "docker 未运行：sudo systemctl start docker"; exit 1; }

COMPOSE="docker compose"
if ! docker compose version >/dev/null 2>&1; then
  if command -v docker-compose >/dev/null 2>&1; then COMPOSE="docker-compose"; else
    echo "缺少 compose 插件：sudo apt-get install -y docker-compose-v2"; exit 1
  fi
fi

echo "== 2/4 启动容器 =="
mkdir -p data/qdrant data/minio data/rocketmq/store data/rocketmq/logs
$COMPOSE -f docker-compose.infra.yml up -d

echo "== 3/4 等待就绪（20s）=="
sleep 20

echo "== 4/4 自检 =="
echo -n "qdrant   6333 : "; curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:6333/collections || true
echo -n "minio    9100 : "; curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:9100/minio/health/live || true
echo -n "namesrv  9876 : "; (echo > /dev/tcp/127.0.0.1/9876) >/dev/null 2>&1 && echo OK || echo FAIL

$COMPOSE -f docker-compose.infra.yml ps
echo ""
echo "完成。Windows 侧自检：powershell -File kexiaomiao\\docs\\infra-check.ps1"