#!/usr/bin/env python3
"""Estimate when front→EU / BG / probe_fail spikes started."""
import sqlite3
import time

db = sqlite3.connect("/var/lib/k-pax/k-pax.db")
now = int(time.time())

print("=== probe_fail by day (7d) ===")
for r in db.execute(
    """
    SELECT date(created_at,'unixepoch','+3 hours') d, COUNT(*) c
    FROM client_events
    WHERE event='probe_fail' AND created_at>?
    GROUP BY 1 ORDER BY 1
    """,
    (now - 7 * 86400,),
):
    print(r[0], r[1])

print("=== connect_ok by day (7d) ===")
for r in db.execute(
    """
    SELECT date(created_at,'unixepoch','+3 hours') d, COUNT(*) c
    FROM client_events
    WHERE event='connect_ok' AND created_at>?
    GROUP BY 1 ORDER BY 1
    """,
    (now - 7 * 86400,),
):
    print(r[0], r[1])

print("=== probe_fail media/front host by day ===")
for r in db.execute(
    """
    SELECT date(created_at,'unixepoch','+3 hours') d, COUNT(*) c
    FROM client_events
    WHERE event='probe_fail' AND created_at>?
      AND (host LIKE '%nastolkashop%' OR port BETWEEN 2443 AND 2499)
    GROUP BY 1 ORDER BY 1
    """,
    (now - 7 * 86400,),
):
    print(r[0], r[1])

print("=== first/last BG connect_ok 7d ===")
for r in db.execute(
    """
    SELECT datetime(MIN(created_at),'unixepoch','+3 hours'),
           datetime(MAX(created_at),'unixepoch','+3 hours'),
           COUNT(*)
    FROM client_events
    WHERE event='connect_ok' AND country_id='bg' AND created_at>?
    """,
    (now - 7 * 86400,),
):
    print(r)

print("=== journal hints not available here ===")
