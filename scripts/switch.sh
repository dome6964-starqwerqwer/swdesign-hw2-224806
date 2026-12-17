#!/usr/bin/env bash
# 블루그린 전환 (되돌리기도 같은 스크립트)
#   1) 대상의 /health 를 proxy 컨테이너 안에서 확인 (nginx 가 실제로 요청을 넘길 길과 같은 길)
#   2) 정상일 때만 nginx 설정의 대상 이름을 바꾸고 문법 검사(nginx -t)
#   3) nginx -s reload : 멈추지 않고 설정만 다시 읽는다
#   4) 사용자 포트(8080)가 새 판으로 응답하는지 확인, 아니면 원래 대상으로 자동 복구
# 사용법: bash scripts/switch.sh green      (되돌리기: bash scripts/switch.sh blue)
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/config.sh

TARGET=${1:-}
case "$TARGET" in
  blue|green) ;;
  *) echo "사용법: bash scripts/switch.sh blue|green" >&2; exit 2 ;;
esac
if [ -z "$(docker ps -q --filter 'name=^proxy$')" ] || [ ! -f "$LIVE_CONF" ]; then
  echo "proxy 가 실행 중이 아닙니다. 먼저 bash scripts/up.sh 를 실행하세요." >&2
  exit 1
fi

now_ms() { date +%s%3N; }
set_target() { sed -i "s#http://[a-z]*:$APP_PORT#http://$1:$APP_PORT#" "$LIVE_CONF"; }

T0=$(now_ms)
CURRENT=$(active_color)
echo "[0/4] 현재 대상: $CURRENT → 새 대상: $TARGET"

# 1) 상태 확인 (최대 3번, 1초 간격)
HEALTH=""
for _ in 1 2 3; do
  if HEALTH=$(docker exec proxy wget -qO- -T 2 "http://$TARGET:$APP_PORT/health" 2>/dev/null) \
     && printf '%s' "$HEALTH" | grep -q '"status": *"ok"'; then
    break
  fi
  HEALTH=""
  sleep 1
done
if [ -z "$HEALTH" ]; then
  echo "[1/4] 상태 확인 실패: $TARGET 이(가) 정상 응답하지 않음 → 전환하지 않고 현재 대상($CURRENT) 유지" >&2
  exit 1
fi
NEW_VERSION=$(printf '%s' "$HEALTH" | sed -n 's/.*"version": *"\([^"]*\)".*/\1/p')
echo "[1/4] 상태 확인 통과: $TARGET/health → $HEALTH"

# 2) 설정 변경 + 문법 검사
set_target "$TARGET"
if ! docker exec proxy nginx -t >/dev/null 2>&1; then
  set_target "$CURRENT"
  echo "[2/4] nginx 설정 검사 실패 → 원래 대상($CURRENT)으로 되돌림" >&2
  exit 1
fi
echo "[2/4] 설정 변경: proxy_pass http://$TARGET:$APP_PORT (nginx -t 통과)"

# 3) 멈추지 않고 설정만 다시 읽기
docker exec proxy nginx -s reload >/dev/null 2>&1
echo "[3/4] nginx -s reload"

# 4) 사용자 포트로 확인 (최대 약 3초)
GOT=""
for _ in $(seq 1 30); do
  GOT=$(curl -s -m 1 "localhost:$PROXY_PORT/health")
  printf '%s' "$GOT" | grep -q "\"version\": *\"$NEW_VERSION\"" && break
  GOT=""
  sleep 0.1
done
if [ -z "$GOT" ]; then
  set_target "$CURRENT"
  docker exec proxy nginx -s reload >/dev/null 2>&1
  echo "[4/4] 전환 확인 실패 → 원래 대상($CURRENT)으로 자동 복구" >&2
  exit 1
fi
T1=$(now_ms)
echo "[4/4] 전환 완료: $CURRENT → $TARGET | localhost:$PROXY_PORT/health → $GOT | 걸린 시간 $((T1 - T0)) ms"
