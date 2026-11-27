from __future__ import annotations

from tests.conftest import register_and_get_headers


def test_saved_destinations_crud_and_user_isolation(client):
    user1_headers, _ = register_and_get_headers(client, email="u1@example.com")
    user2_headers, _ = register_and_get_headers(client, email="u2@example.com")

    created = client.post(
        "/destinations",
        headers=user1_headers,
        json={
            "label": "College",
            "place_name": "IIIT Hyderabad",
            "address": "Gachibowli, Hyderabad",
            "latitude": 17.4449,
            "longitude": 78.3498,
        },
    )
    assert created.status_code == 201
    dest_id = created.json()["id"]

    # User 1 sees it; User 2 does not
    assert len(client.get("/destinations", headers=user1_headers).json()) == 1
    assert len(client.get("/destinations", headers=user2_headers).json()) == 0

    # User 2 cannot rename or delete User 1's destination
    assert (
        client.patch(
            f"/destinations/{dest_id}",
            headers=user2_headers,
            json={"label": "Hacked"},
        ).status_code
        == 404
    )
    assert client.delete(f"/destinations/{dest_id}", headers=user2_headers).status_code == 404

    # User 1 can rename and delete
    renamed = client.patch(
        f"/destinations/{dest_id}",
        headers=user1_headers,
        json={"label": "Campus"},
    )
    assert renamed.status_code == 200
    assert renamed.json()["label"] == "Campus"

    deleted = client.delete(f"/destinations/{dest_id}", headers=user1_headers)
    assert deleted.status_code == 200
    assert len(client.get("/destinations", headers=user1_headers).json()) == 0
