#!/usr/bin/env bash
# 끊긴 요청 측정
#   URL 에 INTERVAL 초 간격으로 요청을 계속 보내면서, 중간에 '명령'(전환 또는 교체)을 실행한다.
#   명령 전 WARMUP 초, 명령이 끝난 뒤 TAIL 초 동안 더 보내고 멈춘다.
#   200 이외의 응답과 1초 안에 응답이 없는 요청(000)을 실패로 센다.
# 사용법: bash scripts/measure.sh <이름> <URL> <명령...>
#   bash scripts/measure.sh bluegreen http://localhost:8080/seats bash scripts/switch.sh green
#   bash scripts/measure.sh recreate  http://localhost:8090/seats bash scripts/recreate.sh v0.2.0
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

if [ $# -lt 3 ]; then
  echo "사용법: bash scripts/measure.sh <이름> <URL> <명령...>" >&2
  exit 2
fi
NAME=$1
URL=$2
shift 2
INTERVAL=${INTERVAL:-0.1}   # 요청 간격(초): 과제 조건은 1초보다 짧게
WARMUP=${WARMUP:-2}         # 명령 전 측정 시간(초)
TAIL=${TAIL:-3}             # 명령 후 측정 시간(초)

now_ms() { date +%s%3N; }
code_of() { curl -s -o /dev/null -m 1 -w '%{http_code}' "$1"; }

# 측정 전 점검: 시작할 때 정상(200)이어야 비교가 공정하다.
for _ in $(seq 1 20); do
  [ "$(code_of "$URL")" = 200 ] && break
  sleep 0.5
done
if [ "$(code_of "$URL")" != 200 ]; then
  echo "측정 중단: $URL 이(가) 지금 200 으로 응답하지 않습니다." >&2
  exit 1
fi

mkdir -p results
STAMP=$(date +%Y%m%d-%H%M%S)
CSV="results/$STAMP-$NAME.csv"
STOP="results/.stop-$STAMP"
echo "seq,t_ms,code" > "$CSV"

(
  i=0
  while [ ! -e "$STOP" ]; do
    i=$((i + 1))
    t=$(now_ms)
    echo "$i,$t,$(code_of "$URL")" >> "$CSV"
    sleep "$INTERVAL"
  done
) &
LOOP=$!

sleep "$WARMUP"
echo "▶ 측정 중 실행: $*"
A0=$(now_ms)
"$@"
RC=$?
A1=$(now_ms)
sleep "$TAIL"
touch "$STOP"
wait "$LOOP"
rm -f "$STOP"

[ -f results/summary.tsv ] ||
  printf 'name\tstamp\tinterval_s\trequests\tok\tfailed\toutage_min_s\toutage_max_s\taction_ms\n' > results/summary.tsv

tail -n +2 "$CSV" | awk -F, -v name="$NAME" -v stamp="$STAMP" -v iv="$INTERVAL" \
    -v ams="$((A1 - A0))" -v rc="$RC" -v csv="$CSV" '
  { n++; t[n] = $2; c[n] = $3
    if ($3 == "200") ok++; else { fail++; if (!ff) ff = n; lf = n } }
  END {
    codes = ""
    for (i = 1; i <= n; i++) codes = codes c[i] " "
    rle = ""; run = 1
    for (i = 2; i <= n + 1; i++) {
      if (i <= n && c[i] == c[i - 1]) run++
      else { rle = rle (rle == "" ? "" : " → ") c[i - 1] "×" run; run = 1 }
    }
    period = (n > 1) ? (t[n] - t[1]) / (n - 1) / 1000 : 0
    lo = 0; hi = 0
    if (fail) {
      lo = (t[lf] - t[ff]) / 1000
      p = (ff > 1) ? t[ff - 1] : t[ff]
      q = (lf < n) ? t[lf + 1] : t[lf]
      hi = (q - p) / 1000
    }
    printf "응답 코드: %s\n", codes
    printf "연속 구간: %s\n", rle
    printf "결과: 요청 %d번 (실제 평균 간격 %.3f초) · 정상 %d · 실패 %d\n", n, period, ok, fail
    if (fail) printf "끊긴 시간: %.2f ~ %.2f초 (첫 실패~마지막 실패 / 실패 앞뒤 정상 응답 사이)\n", lo, hi
    else      printf "끊긴 시간: 0초 (실패 없음)\n"
    printf "명령 실행 시간: %d ms (종료 코드 %d)\n", ams, rc
    printf "원자료: %s\n", csv
    if (n > 0 && c[n] != "200") printf "주의: 마지막 요청까지 실패 → TAIL 을 늘려(예: TAIL=6) 다시 측정하세요.\n"
    printf "%s\t%s\t%s\t%d\t%d\t%d\t%.2f\t%.2f\t%d\n", name, stamp, iv, n, ok, fail, lo, hi, ams >> "results/summary.tsv"
  }'
