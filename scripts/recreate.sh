#!/usr/bin/env bash
# 비교 실험: 같은 포트 교체 (지난달까지의 수동 배포 방식)
#   가상머신 8090번 포트의 solo 컨테이너를 멈추고(stop) 지운 뒤, 같은 포트로 새 판을 띄운다.
# 사용법: bash scripts/recreate.sh v0.2.0     (처음 준비: bash scripts/recreate.sh v0.1.0)
set -euo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/config.sh

TAG=${1:?사용법: bash scripts/recreate.sh <태그>}
docker stop solo >/dev/null 2>&1 || true
docker rm solo >/dev/null 2>&1 || true
docker run -d --name solo -p "$SOLO_PORT:$APP_PORT" "$IMAGE:$TAG" >/dev/null
echo "solo 교체: $IMAGE:$TAG (포트 $SOLO_PORT)"
