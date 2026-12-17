"""LumaDesk 좌석 예약 API (SW설계 과제 2)."""
import os

from flask import Flask, jsonify

VERSION = "0.2.0"

app = Flask(__name__)

# 좌석 자료: 과제 조건대로 코드 안의 고정 목록을 쓴다.
# v0.2.0: 좌석마다 층(floor) 정보를 추가했다.
SEATS = [
    {"id": "A1", "floor": 1, "reserved": False},
    {"id": "A2", "floor": 1, "reserved": True},
    {"id": "A3", "floor": 1, "reserved": False},
    {"id": "B1", "floor": 2, "reserved": False},
    {"id": "B2", "floor": 2, "reserved": True},
    {"id": "B3", "floor": 2, "reserved": False},
]


def feature_on(name):
    """기능 깃발: 환경 변수 값이 on이면 켜진 것으로 본다(없으면 꺼짐).

    컨테이너의 환경 변수는 실행할 때 정해지므로, 켜고 끄려면
    이미지를 다시 빌드하지 않고 컨테이너만 새 설정(-e)으로 다시 실행한다.
    """
    return os.getenv(name, "off").strip().lower() == "on"


def available_seats():
    """예약되지 않은 좌석만 고른다."""
    return [seat for seat in SEATS if not seat["reserved"]]


@app.get("/health")
def health():
    return jsonify(status="ok", version=VERSION)


@app.get("/seats")
def seats():
    show_floor = feature_on("FEATURE_SEAT_FLOOR")
    items = []
    for seat in available_seats():
        item = {"id": seat["id"]}
        if show_floor:
            item["floor"] = seat["floor"]
        items.append(item)
    return jsonify(seats=items, count=len(items))


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
