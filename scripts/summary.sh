#!/usr/bin/env bash
# 측정 결과 모아 보기: results/summary.tsv 를 회차별로 보여 주고, 방식별 평균·최소·최대를 낸다.
# 사용법: bash scripts/summary.sh
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

F=results/summary.tsv
if [ ! -f "$F" ]; then
  echo "측정 결과가 없습니다. 먼저 bash scripts/measure.sh 를 실행하세요." >&2
  exit 1
fi

echo "== 회차별 결과"
awk -F'\t' '
  NR == 1 { printf "%-10s %-16s %8s %8s %9s %14s %10s\n", "method", "stamp", "requests", "failed", "interval", "outage(s)", "action_ms"; next }
  { printf "%-10s %-16s %8d %8d %9s %6.2f ~ %-5.2f %10d\n", $1, $2, $4, $6, $3, $7, $8, $9 }' "$F"

echo
echo "== 방식별 요약"
awk -F'\t' '
  NR > 1 {
    k = $1; n[k]++; f[k] += $6; lo[k] += $7; hi[k] += $8; a[k] += $9
    if (!(k in mn) || $6 < mn[k]) mn[k] = $6
    if (!(k in mx) || $6 > mx[k]) mx[k] = $6
  }
  END {
    for (k in n)
      printf "%s: %d회 · 실패 평균 %.1f개 (최소 %d, 최대 %d) · 끊긴 시간 평균 %.2f~%.2f초 · 명령 평균 %d ms\n",
             k, n[k], f[k] / n[k], mn[k], mx[k], lo[k] / n[k], hi[k] / n[k], a[k] / n[k]
  }' "$F"
