from __future__ import annotations

from tests.conftest import register_and_get_headers


def test_journey_lifecycle_duplicate_prevention_and_isolation(client):
    u1_headers, _ = register_and_get_headers(client, email="j1@example.com")
    u2_headers, _ = register_and_get_headers(client, email="j2@example.com")

    payload = {
        "origin_name": "Miyapur Metro",
        "origin_lat": 17.4967,
        "origin_lon": 78.3614,
        "destination_name": "Ameerpet Metro",
        "destination_address": "Ameerpet, Hyderabad",
        "destination_lat": 17.4375,
        "destination_lon": 78.4483,
        "initial_distance_meters": 12400.0,
    }

    started = client.post("/journeys", headers=u1_headers, json=payload)
    assert started.status_code == 201
    jid = started.json()["id"]

    # Duplicate ongoing journey rejected
    dup = client.post("/journeys", headers=u1_headers, json=payload)
    assert dup.status_code == 409

    # User 2 does not see User 1's active journey
    assert client.get("/journeys/active", headers=u2_headers).json()["journey"] is None
    assert client.patch(f"/journeys/{jid}", headers=u2_headers, json={"status": "paused"}).status_code == 404

    # Pause, resume, alert flags, and complete
    paused = client.patch(f"/journeys/{jid}", headers=u1_headers, json={"status": "paused"})
    assert paused.status_code == 200
    assert paused.json()["status"] == "paused"

    resumed = client.patch(
        f"/journeys/{jid}",
        headers=u1_headers,
        json={"status": "active", "alert_10_sent": True},
    )
    assert resumed.status_code == 200
    assert resumed.json()["alert_10_sent"] is True

    # Cannot delete an active journey
    assert client.delete(f"/journeys/{jid}", headers=u1_headers).status_code == 409

    completed = client.patch(
        f"/journeys/{jid}",
        headers=u1_headers,
        json={"status": "completed", "arrival_sent": True},
    )
    assert completed.status_code == 200
    assert completed.json()["ended_at"] is not None

    # Active is now null; history contains 1 record
    assert client.get("/journeys/active", headers=u1_headers).json()["journey"] is None
    assert len(client.get("/journeys", headers=u1_headers).json()) == 1

    # Clear history removes completed journey
    assert client.delete("/journeys", headers=u1_headers).status_code == 200
    assert len(client.get("/journeys", headers=u1_headers).json()) == 0
