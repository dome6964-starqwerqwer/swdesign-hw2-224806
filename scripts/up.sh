#!/usr/bin/env bash
# 컨테이너 실행: blue(v0.1.0 → 8081), green(v0.2.0 → 8082), proxy(nginx 8080 → blue)
# 사용법: bash scripts/up.sh [blue 태그] [green 태그]
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/config.sh

BLUE_TAG=${1:-v0.1.0}
GREEN_TAG=${2:-v0.2.0}
echo "== 이미지: $IMAGE"

docker rm -f proxy blue green >/dev/null 2>&1 || true
docker network inspect "$NET" >/dev/null 2>&1 || docker network create "$NET" >/dev/null

echo "== 레지스트리(ghcr.io)에서 테스트를 통과한 이미지 받기"
docker pull -q "$IMAGE:$BLUE_TAG"
docker pull -q "$IMAGE:$GREEN_TAG"

echo "== blue, green 을 서로 다른 포트로 함께 실행"
bash scripts/run.sh blue "$BLUE_TAG"
bash scripts/run.sh green "$GREEN_TAG"

echo "== nginx 프록시 실행 (처음 대상: blue)"
mkdir -p "$LIVE_DIR"
cp deploy/nginx/default.conf "$LIVE_CONF"
docker run -d --name proxy --network "$NET" -p "$PROXY_PORT:80" \
  -v "$PWD/$LIVE_DIR:/etc/nginx/conf.d:ro" nginx:alpine >/dev/null
for _ in $(seq 1 40); do
  curl -fs "localhost:$PROXY_PORT/health" >/dev/null 2>&1 && break
  sleep 0.25
done

echo
docker ps --filter "network=$NET" --format 'table {{.Names}}\t{{.Image}}\t{{.Ports}}\t{{.Status}}'
echo
for p in "$BLUE_PORT" "$GREEN_PORT" "$PROXY_PORT"; do
  printf 'localhost:%s/health → %s\n' "$p" "$(curl -s "localhost:$p/health")"
done
