# swdesign-hw2-224806

SW설계 과제 2: 좌석 예약 서비스의 릴리스 자동화와 무중단 배포 (김주영, 224806)

LumaDesk 스터디카페 좌석 예약 API를 **태그 push → 테스트 → 이미지 빌드·업로드(ghcr.io) → 블루그린 전환 → 되돌리기** 순서로 배포한다.

```
 사용자(키오스크·휴대전화)
          │ :8080
          ▼
   proxy (nginx:alpine) ── proxy_pass ──▶ blue  (v0.1.0)   가상머신 :8081 → 컨테이너 :5000
                                     └──▶ green (v0.2.0)   가상머신 :8082 → 컨테이너 :5000
   (세 컨테이너는 hw2net 네트워크에서 이름으로 서로를 찾는다)
```

| 항목 | 내용 |
|---|---|
| 서비스 | Flask + gunicorn. `GET /health` → `{"status":"ok","version":"0.2.0"}`, `GET /seats` → 빈 좌석 목록 |
| 릴리스 | `.github/workflows/release.yml`: `v*` 태그 push → `test` 잡 → 통과 시에만 `release` 잡(`needs: test`) |
| 이미지 | `ghcr.io/<아이디>/swdesign-hw2-224806:<태그>` (이미지 태그 = Git 태그 = `/health`의 version) |
| 기능 깃발 | `FEATURE_SEAT_FLOOR=on`이면 `/seats`에 좌석 층(floor)을 표시 (v0.2.0부터, 기본은 꺼짐) |

## 판 기록

| 태그 | 변경 | 결과 |
|---|---|---|
| v0.1.0 | `/health`, `/seats` | 테스트 통과 → 이미지 업로드 |
| v0.2.0 | 좌석 층 정보 + 기능 깃발 | 테스트 통과 → 이미지 업로드 |
| v0.3.0 | 실패 확인용: 예약된 좌석이 빈 좌석 목록에 섞이는 결함을 일부러 넣음 (main에 합치지 않음) | `test` 잡 실패 → `release` 잡 건너뜀 → 이미지 없음 |

## 실행 순서

준비: 가상머신에 Docker, git, curl. 로컬 테스트는 아래와 같다.

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -v
```

### 1. 릴리스

```bash
git tag v0.2.0
git push origin v0.2.0     # Actions의 release 워크플로가 자동으로 시작된다
```

- `test` 잡: 태그와 `app.py`의 `VERSION`이 같은지 확인한 뒤 `pytest -v`
- `release` 잡: `test`가 통과했을 때만 이미지를 빌드해 ghcr.io에 태그와 같은 이름으로 올린다

### 2. 컨테이너 실행

```bash
bash scripts/up.sh         # blue=v0.1.0(8081), green=v0.2.0(8082), proxy(8080) → blue
```

### 3. 전환

```bash
bash scripts/switch.sh green
```

`switch.sh`는 ① proxy 컨테이너 안에서 green의 `/health` 확인 → ② 정상일 때만 nginx 대상 변경과 `nginx -t` → ③ `nginx -s reload` → ④ 8080번이 새 판으로 응답하는지 확인(아니면 자동 복구) 순서로 동작한다.

끊긴 요청 측정 (0.1초 간격으로 요청을 보내는 동안 전환하거나 교체):

```bash
bash scripts/measure.sh bluegreen http://localhost:8080/seats bash scripts/switch.sh green

# 비교: 같은 포트(8090)에서 컨테이너를 멈추고 새로 띄우는 방식
bash scripts/recreate.sh v0.1.0
bash scripts/measure.sh recreate http://localhost:8090/seats bash scripts/recreate.sh v0.2.0

bash scripts/summary.sh    # 회차별 결과와 방식별 평균
```

### 4. 되돌리기

```bash
time bash scripts/switch.sh blue
```

### 기능 깃발 (이미지를 다시 빌드하지 않음)

```bash
bash scripts/run.sh green v0.2.0 FEATURE_SEAT_FLOOR=on    # 쉬는 쪽(green)만 새 설정으로 다시 실행
curl -s localhost:8082/seats                             # 층 정보가 보임
bash scripts/switch.sh green                             # 사용자에게 공개
```

정리: `bash scripts/down.sh`

## 파일

```
app.py                         좌석 예약 API (VERSION, /health, /seats, 기능 깃발)
test_app.py                    pytest 테스트 6개 (기능 깃발 켜짐·꺼짐 모두 검사)
requirements.txt               실행용 패키지 (버전 고정)
requirements-dev.txt           테스트용 패키지
Dockerfile                     python:3.12-slim, 일반 사용자 실행, HEALTHCHECK, gunicorn
.github/workflows/release.yml  태그 기반 릴리스 워크플로
deploy/nginx/default.conf      nginx 설정 원본 (처음 대상: blue)
scripts/config.sh              공통 설정 (이미지 이름, 포트)
scripts/up.sh                  컨테이너 실행
scripts/run.sh                 blue/green 하나를 판·환경 변수를 지정해 다시 실행
scripts/switch.sh              상태 확인 후 전환 (되돌리기도 같은 스크립트)
scripts/measure.sh             끊긴 요청 측정 (원자료: results/*.csv)
scripts/recreate.sh            비교용 같은 포트 교체
scripts/summary.sh             측정 결과 요약
scripts/down.sh                정리
```

## 설계 원칙

- **판 번호는 하나로 맞춘다.** Git 태그 = 이미지 태그 = `/health`의 version이다. 태그와 `VERSION`이 다르면 워크플로가 실패한다.
- **이미지는 덮어쓰지 않는다.** `latest`를 쓰지 않고 판마다 남겨야 이전 판으로 되돌릴 수 있다.
- **상태 확인은 nginx가 요청을 넘길 길과 같은 길로 한다.** proxy 컨테이너 안에서 `http://green:5000/health`를 조회한다.
- **지금 요청을 받는 쪽은 건드리지 않는다.** `run.sh`는 운영 중인 색을 다시 띄우려 하면 거부한다.
- **한 번 빌드한 이미지를 그대로 쓰고, 차이는 실행할 때 준다.** 기능 깃발은 환경 변수(`-e`)로만 바꾼다.
- 실행 중 nginx 설정(`deploy/live/`)은 저장소에 올리지 않는다. 원본은 `deploy/nginx/default.conf`이다.
