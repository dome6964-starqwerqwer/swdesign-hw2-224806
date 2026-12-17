# shellcheck shell=bash disable=SC2034
# 공통 설정: 다른 스크립트가 source 해서 쓴다.

# 이미지 이름: git 원격 주소(github.com/아이디/저장소)로 만들고 소문자로 바꾼다.
# (ghcr.io 이미지 이름은 소문자만 허용) 직접 정하려면: IMAGE=ghcr.io/아이디/저장소 bash scripts/...
if [ -z "${IMAGE:-}" ]; then
  _origin=$(git config --get remote.origin.url 2>/dev/null || true)
  _slug=$(printf '%s' "$_origin" | sed -E 's#^(git@github\.com:|https://github\.com/)##; s#\.git$##')
  IMAGE="ghcr.io/$(printf '%s' "${_slug:-dome6964-starqwerqwer/swdesign-hw2-224806}" | tr '[:upper:]' '[:lower:]')"
fi

NET=hw2net             # 컨테이너끼리 이름(blue, green)으로 찾는 가상 네트워크
APP_PORT=5000          # 컨테이너 안에서 앱이 듣는 포트
BLUE_PORT=8081         # 가상머신 8081 → blue
GREEN_PORT=8082        # 가상머신 8082 → green
PROXY_PORT=8080        # 사용자가 접속하는 포트 → nginx(proxy)
SOLO_PORT=8090         # 비교 실험(같은 포트 교체)용
LIVE_DIR=deploy/live   # 실행 중 nginx 설정 폴더 (proxy 컨테이너에 읽기 전용으로 연결)
LIVE_CONF=$LIVE_DIR/default.conf

# nginx 설정에서 지금 대상 이름(blue/green)을 읽는다.
active_color() {
  sed -n 's#.*proxy_pass http://\([a-z]*\):.*#\1#p' "$LIVE_CONF" 2>/dev/null
}
