"""LumaDesk 좌석 예약 API (SW설계 과제 2)."""
from flask import Flask, jsonify

VERSION = "0.1.0"

app = Flask(__name__)

# 좌석 자료: 과제 조건대로 코드 안의 고정 목록을 쓴다.
SEATS = [
    {"id": "A1", "reserved": False},
    {"id": "A2", "reserved": True},
    {"id": "A3", "reserved": False},
    {"id": "B1", "reserved": False},
    {"id": "B2", "reserved": True},
    {"id": "B3", "reserved": False},
]


def available_seats():
    """예약되지 않은 좌석만 고른다."""
    return [seat for seat in SEATS if not seat["reserved"]]


@app.get("/health")
def health():
    return jsonify(status="ok", version=VERSION)


@app.get("/seats")
def seats():
    items = [{"id": seat["id"]} for seat in available_seats()]
    return jsonify(seats=items, count=len(items))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
