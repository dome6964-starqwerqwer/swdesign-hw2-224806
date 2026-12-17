import re

import pytest

from app import VERSION, app


@pytest.fixture()
def client():
    return app.test_client()


def test_health_returns_ok_and_version(client):
    res = client.get("/health")
    assert res.status_code == 200
    assert res.get_json() == {"status": "ok", "version": VERSION}


def test_version_looks_like_x_y_z():
    assert re.fullmatch(r"\d+\.\d+\.\d+", VERSION)


def test_seats_lists_only_available_seats(client):
    body = client.get("/seats").get_json()
    assert [seat["id"] for seat in body["seats"]] == ["A1", "A3", "B1", "B3"]
    assert body["count"] == 4


def test_reserved_seats_are_not_listed(client):
    ids = {seat["id"] for seat in client.get("/seats").get_json()["seats"]}
    assert ids.isdisjoint({"A2", "B2"})
