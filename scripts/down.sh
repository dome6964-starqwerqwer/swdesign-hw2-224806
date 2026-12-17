#!/usr/bin/env bash
# 정리: 과제용 컨테이너와 네트워크를 지운다 (이미지와 측정 결과는 남는다).
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
source scripts/config.sh

docker rm -f proxy blue green solo >/dev/null 2>&1
docker network rm "$NET" >/dev/null 2>&1
rm -rf "$LIVE_DIR"
echo "남은 컨테이너: $(docker ps -a --format '{{.Names}}' | tr '\n' ' ')"
docker images "$IMAGE"
