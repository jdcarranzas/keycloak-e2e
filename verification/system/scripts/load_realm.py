"""Loads the test realm through the Admin API (R3) and waits until every given URL serves it.

Usage: python load_realm.py REALM.json URL [URL ...]   (env BASE_URL, ADMIN_USER, ADMIN_PASSWORD)
"""

import json
import os
import sys
import time

import requests

BASE_URL = os.environ["BASE_URL"].rstrip("/")
DEADLINE = 120  # s


def main(path: str, urls: list[str]) -> int:
    with open(path, encoding="utf-8") as file:
        realm = json.load(file)
    token = requests.post(
        f"{BASE_URL}/realms/master/protocol/openid-connect/token",
        data={
            "grant_type": "password",
            "client_id": "admin-cli",
            "username": os.environ["ADMIN_USER"],
            "password": os.environ["ADMIN_PASSWORD"],
        },
        timeout=30,
    )
    token.raise_for_status()
    headers = {"Authorization": f"Bearer {token.json()['access_token']}"}
    created = requests.post(f"{BASE_URL}/admin/realms", json=realm, headers=headers, timeout=60)
    print(f"load_realm: POST /admin/realms -> {created.status_code}")
    if created.status_code != 201:
        return 1
    end = time.monotonic() + DEADLINE
    pending = [f"{u.rstrip('/')}/realms/{realm['realm']}" for u in urls]
    while pending and time.monotonic() < end:
        pending = [u for u in pending if requests.get(u, timeout=10).status_code != 200]
        if pending:
            time.sleep(0.5)
    print(f"load_realm: {'not served by ' + ', '.join(pending) if pending else 'served by ' + ', '.join(urls)}")
    return 1 if pending else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2:]))
