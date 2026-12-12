"""Payment grant/chargeback decision helpers (P0.5 idempotency + tenant isolation).

Pure functions used by panel grant/chargeback paths. Keep behavior fail-closed:
duplicate confirms must not re-extend subscription; cross-brand shop callbacks refuse.
"""
from __future__ import annotations

import re
from urllib.parse import urlparse

# Platega docs: payment form host is not constant — take redirect as returned,
# but only allow known Platega / PayPlatega HTTPS hosts (no open redirect).
_PLATEGA_REDIRECT_EXACT = frozenset(
    {
        "pay.platega.io",
        "payment.platega.com",
        "app.payplatega.com",
        "app.platega.io",
    }
)
# Live Platega forms currently redirect to payment.platega.com (.com, not .io).
_PLATEGA_REDIRECT_SUFFIXES = (
    ".platega.io",
    ".platega.com",
    ".payplatega.com",
    ".payplatform.cc",
)


def pay_redirect_host_ok(host: str | None) -> bool:
    h = (host or "").lower().strip().rstrip(".")
    if not h or "/" in h or ":" in h:
        return False
    if h in _PLATEGA_REDIRECT_EXACT:
        return True
    return any(h.endswith(suf) for suf in _PLATEGA_REDIRECT_SUFFIXES)


def pay_redirect_ok(url: str) -> bool:
    parsed = urlparse(str(url or ""))
    if parsed.scheme != "https":
        return False
    return pay_redirect_host_ok(parsed.hostname)


def platega_buyer_email(
    contact: str | None,
    public_id: str | None,
    telegram_chat_id: int | None = None,
) -> str:
    """Stable buyer id for Platega metadata.user_email (required by current docs)."""
    raw = str(contact or "").strip()
    if raw and not raw.startswith("@") and "@" in raw:
        return raw.lower()
    if telegram_chat_id is not None:
        try:
            return "%d@telegram.org" % int(telegram_chat_id)
        except (TypeError, ValueError):
            pass
    pid = re.sub(r"[^a-zA-Z0-9]", "", str(public_id or ""))[:32] or "buyer"
    return "%s@mail.ru" % pid.lower()


def early_invoice_result(status: str | None) -> str | None:
    """Terminal result before remote confirm, or None to continue."""
    if status is None:
        return "missing"
    if status == "CONFIRMED":
        return "duplicate"
    return None


def early_chargeback_result(status: str | None) -> str | None:
    if status is None:
        return "missing"
    if status == "CHARGEBACKED":
        return "duplicate"
    return None


def shop_matches_invoice_brand(invoice_brand: str, shop: str | None) -> bool:
    """When shop is set (callback brand), it must equal the invoice user's brand."""
    if shop is None:
        return True
    return shop == (invoice_brand or "kpax")


def invoice_amount_ok(amount: int, currency: str, expected_amount: int) -> bool:
    return int(amount) == int(expected_amount) and currency == "RUB"


def claim_update_means_duplicate(updated_rowcount: int) -> bool:
    """After BEGIN IMMEDIATE status flip: anything other than 1 row is a race/duplicate."""
    return updated_rowcount != 1


def grant_invoice_outcome(
    status: str | None,
    updated_rowcount: int,
) -> str | None:
    """Fail-closed grant: duplicate confirm or lost CAS → terminal; else proceed (None)."""
    early = early_invoice_result(status)
    if early is not None:
        return early
    if claim_update_means_duplicate(updated_rowcount):
        return "duplicate"
    return None
