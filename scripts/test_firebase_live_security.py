#!/usr/bin/env python3
"""Opt-in security smoke test using only two disposable QA accounts/cards.

No customer records are read or modified. Credentials stay in process memory.
The Firebase Emulator suite provides the full invalid-data/legacy coverage.
"""
import argparse
import json
import plistlib
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path


class HTTPFailure(Exception):
    def __init__(self, code):
        self.code = code
        super().__init__(f"HTTP {code}")


def request(url, method="GET", data=None):
    body = None if data is None else json.dumps(data).encode()
    headers = {"Content-Type": "application/json"}
    try:
        with urllib.request.urlopen(urllib.request.Request(url, body, headers, method=method), timeout=20) as response:
            return json.load(response)
    except urllib.error.HTTPError as error:
        # Never include response credentials or a token-bearing URL in output.
        raise HTTPFailure(error.code) from None


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--run", action="store_true", help="Create, test and remove two disposable accounts in the configured production project")
    args = parser.parse_args()
    if not args.run:
        parser.error("Live writes require explicit --run; use test_firebase_rules.sh for local tests")
    root = Path(__file__).resolve().parents[1]
    config = plistlib.loads((root / "Resources/GoogleService-Info.plist").read_bytes())
    if config["PROJECT_ID"] != "yarkalyan-6bbef":
        raise RuntimeError("Unexpected Firebase project; live smoke test stopped")
    base = config["DATABASE_URL"].rstrip("/")
    if base != "https://yarkalyan-6bbef-default-rtdb.europe-west1.firebasedatabase.app":
        raise RuntimeError("Unexpected database; live smoke test stopped")

    def auth(action, data):
        key = urllib.parse.urlencode({"key": config["API_KEY"]})
        return request(f"https://identitytoolkit.googleapis.com/v1/accounts:{action}?{key}", "POST", data)

    def db(uid, token=None, method="GET", data=None, suffix=""):
        query = "?" + urllib.parse.urlencode({"auth": token}) if token else ""
        return request(f"{base}/discount/{uid}{suffix}.json{query}", method, data)

    checks = 0

    def denied(action):
        nonlocal checks
        try:
            action()
        except HTTPFailure as error:
            if error.code not in (401, 403):
                raise
            checks += 1
            return
        raise AssertionError("Security rule unexpectedly permitted a forbidden request")

    accounts = []
    try:
        for _ in range(2):
            account = auth("signUp", {
                "email": f"ios-rules-qa-{uuid.uuid4().hex}@example.com",
                "password": uuid.uuid4().hex + "aA1!", "returnSecureToken": True,
            })
            accounts.append(account)
        first, second = accounts
        uid, token = first["localId"], first["idToken"]
        other_uid, other_token = second["localId"], second["idToken"]
        card = {"id": str(uuid.uuid4()), "userId": uid, "cardHolder": "SECURITY QA ONLY",
                "discount": 10, "qrData": "QA-" + uuid.uuid4().hex[:6], "phone": ""}
        denied(lambda: db(uid, method="PUT", data=card))
        assert db(uid, token, "PUT", card) == card
        checks += 1
        assert db(uid, token) == card
        checks += 1
        denied(lambda: db(uid))
        denied(lambda: db(uid, other_token))
        denied(lambda: db(uid, other_token, "PATCH", {"discount": 99}))
        denied(lambda: db(uid, other_token, "DELETE"))
        denied(lambda: db(uid, token, "PATCH", {"discount": 99}))
        denied(lambda: db(uid, token, "PATCH", {"id": "changed-id"}))
        denied(lambda: db(uid, token, "PATCH", {"qrData": "changed-qr"}))
        denied(lambda: db(uid, token, "PATCH", {"discount": 1e30}))
        denied(lambda: db(uid, token, "PATCH", {"role": "admin"}))
        db(uid, token, "PATCH", {"cardHolder": "SECURITY QA UPDATED"})
        checks += 1
        assert db(uid, token)["discount"] == 10
        checks += 1
        db(uid, token, "DELETE")
        assert db(uid, token) is None
        checks += 1
        # A second client can create its own card, but cannot borrow another UID.
        other_card = {**card, "id": str(uuid.uuid4()), "userId": other_uid}
        denied(lambda: db(other_uid, other_token, "PUT", {**other_card, "userId": uid}))
        db(other_uid, other_token, "PUT", other_card)
        checks += 1
        print(f"PASS: {checks} live security checks using disposable QA accounts only")
    finally:
        cleanup_failed = False
        for account in accounts:
            try:
                db(account["localId"], account["idToken"], "DELETE")
                auth("delete", {"idToken": account["idToken"]})
            except Exception:
                cleanup_failed = True
        if cleanup_failed:
            raise RuntimeError("Disposable QA cleanup failed; inspect the isolated ios-rules-qa accounts")
        if accounts:
            print(f"CLEANUP: {len(accounts)} temporary cards and authentication accounts removed")


if __name__ == "__main__":
    main()
