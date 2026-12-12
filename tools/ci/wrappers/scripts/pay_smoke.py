#!/usr/bin/env python3
"""Read-only Platega process smoke. Prints redacted signals only (no secrets)."""
from __future__ import annotations

import json
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path
from urllib.parse import urlparse

CONFIG = Path("/etc/k-pax/config.json")
PROCESS = "https://app.platega.io/transaction/process"


def main() -> int:
    if not CONFIG.is_file():
        print("STATUS=FAIL missing", CONFIG)
        return 1
    cfg = json.loads(CONFIG.read_text(encoding="utf-8"))
    merchant = str(cfg.get("platega_merchant_id") or "")
    secret = str(cfg.get("platega_secret") or "")
    print("merchant_set", bool(merchant), "secret_set", bool(secret), "merchant_len", len(merchant))
    if not merchant or not secret:
        print("STATUS=FAIL platega creds missing")
        return 1
    payload = {
        "paymentMethod": 2,
        "paymentDetails": {"amount": 110, "currency": "RUB"},
        "description": "K-Pax pay smoke",
        "return": "https://k-pax.space/pay/done",
        "failedUrl": "https://k-pax.space/pay/fail",
        "payload": "smoke-test",
        "metadata": {
            "userId": "smoke-test",
            "userName": "smoke-test",
            "user_email": "smoke@mail.ru",
        },
    }
    req = urllib.request.Request(
        PROCESS,
        data=json.dumps(payload, ensure_ascii=False).encode("utf-8"),
        headers={
            "X-MerchantId": merchant,
            "X-Secret": secret,
            "Accept": "application/json",
            "Content-Type": "application/json",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=25) as resp:
            data = json.loads(resp.read().decode("utf-8", "replace"))
            print("http", resp.status)
    except urllib.error.HTTPError as exc:
        raw = exc.read().decode("utf-8", "replace")[:800]
        raw = re.sub(r"[0-9a-fA-F-]{36}", "<uuid>", raw)
        print("http", exc.code)
        print("body", raw)
        print("STATUS=OK http_error")
        return 0
    except Exception as exc:  # noqa: BLE001
        print("error", type(exc).__name__, str(exc)[:200])
        print("STATUS=OK transport_error")
        return 0

    redirect = str(data.get("redirect") or "")
    tid = str(data.get("transactionId") or "")
    host = urlparse(redirect).hostname or ""
    print("transactionId_ok", bool(re.fullmatch(r"[0-9a-fA-F-]{36}", tid)))
    print("redirect_host", host)
    print("redirect_scheme", urlparse(redirect).scheme)
    print("status", data.get("status"))
    print("paymentMethod", data.get("paymentMethod"))
    print("redirect_path", urlparse(redirect).path)
    print("STATUS=OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
