#!/usr/bin/env bash
# blue 또는 green 컨테이너 하나를 지정한 판과 환경 변수로 (다시) 실행한다.
# 이미지는 다시 빌드하지 않고, 레지스트리에서 받은 같은 이미지를 실행 설정만 바꿔 띄운다.
# 사용법: bash scripts/run.sh green v0.2.0 FEATURE_SEAT_FLOOR=on
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/config.sh

if [ $# -lt 2 ]; then
  echo "사용법: bash scripts/run.sh blue|green <태그> [이름=값 ...]" >&2
  exit 2
fi
COLOR=$1
TAG=$2
shift 2
case "$COLOR" in
  blue) PORT=$BLUE_PORT ;;
  green) PORT=$GREEN_PORT ;;
  *) echo "색은 blue 또는 green 이어야 합니다." >&2; exit 2 ;;
esac

# 지금 사용자 요청을 받는 쪽은 건드리지 않는다 (블루그린의 원칙).
if [ -n "$(docker ps -q --filter 'name=^proxy$')" ] && [ "$(active_color)" = "$COLOR" ] \
   && [ "${FORCE:-0}" != 1 ]; then
  echo "거부: $COLOR 은(는) 지금 사용자 요청을 받는 쪽입니다." >&2
  echo "      먼저 'bash scripts/switch.sh <다른 색>'으로 전환한 뒤 실행하세요." >&2
  exit 1
fi

ENV_ARGS=()
for kv in "$@"; do ENV_ARGS+=(-e "$kv"); done

docker rm -f "$COLOR" >/dev/null 2>&1 || true
set -x
docker run -d --name "$COLOR" --network "$NET" -p "$PORT:$APP_PORT" "${ENV_ARGS[@]}" "$IMAGE:$TAG" >/dev/null
{ set +x; } 2>/dev/null

# 앱이 요청을 받을 준비가 될 때까지 기다린다 (최대 10초).
for _ in $(seq 1 40); do
  curl -fs "localhost:$PORT/health" >/dev/null 2>&1 && break
  sleep 0.25
done
if ! RES=$(curl -fs "localhost:$PORT/health"); then
  echo "$COLOR($PORT) 가 10초 안에 준비되지 않았습니다: docker logs $COLOR 로 확인하세요." >&2
  exit 1
fi
echo "$COLOR → localhost:$PORT/health → $RES"
