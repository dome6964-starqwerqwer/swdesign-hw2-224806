FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# 거의 바뀌지 않는 층을 앞에 둔다: 실행용 일반 사용자 만들기
RUN useradd --create-home --uid 10001 app
WORKDIR /app

# 의존 패키지를 먼저 설치: requirements.txt가 그대로면 이 층은 캐시를 다시 쓴다
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# 자주 바뀌는 코드는 마지막에 복사
COPY app.py .

USER app
EXPOSE 5000

# 컨테이너 스스로 상태 확인 (docker ps에 healthy 표시)
HEALTHCHECK --interval=5s --timeout=2s --start-period=5s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:5000/health', timeout=2)"

# Flask 내장 서버는 개발용이므로 운영용 WSGI 서버 gunicorn으로 실행
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "--workers", "2", "--access-logfile", "-", "app:app"]
