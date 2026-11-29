"""Payment grant/chargeback decision helpers (P0.5 idempotency + tenant isolation).

Pure functions used by panel grant/chargeback paths. Keep behavior fail-closed:
duplicate confirms must not re-extend subscription; cross-brand shop callbacks refuse.
"""
from __future__ import annotations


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
