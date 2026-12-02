#!/usr/bin/env python3
"""Recent fail detail from panel DB. Run on kpax."""
from __future__ import annotations

import sqlite3
import time
from collections import Counter
from pathlib import Path

DB = Path("/var/lib/k-pax/k-pax.db")


def main() -> None:
    conn = sqlite3.connect(f"file:{DB}?mode=ro", uri=True)
    conn.row_factory = sqlite3.Row
    cols = {r[1] for r in conn.execute("PRAGMA table_info(client_events)")}
    print("cols", sorted(cols))
    cut = int(time.time()) - 6 * 3600
    rows = conn.execute(
        """
        SELECT * FROM client_events
        WHERE created_at >= ?
          AND event IN ('probe_fail','connect_fail','connect_hang','connect_ok','failover_try')
        ORDER BY created_at DESC
        LIMIT 40
        """,
        (cut,),
    ).fetchall()
    print(f"=== last 6h sample ({len(rows)}) ===")
    for r in rows:
        d = dict(r)
        keep = {
            k: d.get(k)
            for k in (
                "created_at",
                "event",
                "host",
                "port",
                "country",
                "app_version",
                "os",
                "detail",
                "error",
                "message",
                "payload",
                "meta",
            )
            if k in d and d.get(k) not in (None, "")
        }
        print(keep)

    cut24 = int(time.time()) - 86400
    print("=== host|port|event 24h ===")
    for r in conn.execute(
        """
        SELECT COALESCE(host,'?') host, COALESCE(CAST(port AS TEXT),'?') port,
               event, COUNT(*) n
        FROM client_events
        WHERE created_at >= ?
          AND event IN ('probe_fail','connect_fail','connect_hang')
        GROUP BY host, port, event
        ORDER BY n DESC
        LIMIT 30
        """,
        (cut24,),
    ):
        print(f"{r['n']:5d}  {r['host']}:{r['port']}  {r['event']}")

    print("=== media front fails by port 7d ===")
    cut7 = int(time.time()) - 7 * 86400
    for r in conn.execute(
        """
        SELECT COALESCE(CAST(port AS TEXT),'?') port, COUNT(*) n
        FROM client_events
        WHERE created_at >= ?
          AND event = 'probe_fail'
          AND host LIKE '%nastolkashop%'
        GROUP BY port
        ORDER BY n DESC
        """,
        (cut7,),
    ):
        print(f"{r['n']:5d}  port={r['port']}")

    print("=== ok ratio by version 7d ===")
    c_ok = Counter()
    c_pf = Counter()
    for r in conn.execute(
        """
        SELECT COALESCE(app_version,'?') v, event, COUNT(*) n
        FROM client_events
        WHERE created_at >= ?
          AND event IN ('connect_ok','probe_fail')
        GROUP BY v, event
        """,
        (cut7,),
    ):
        if r["event"] == "connect_ok":
            c_ok[r["v"]] = r["n"]
        else:
            c_pf[r["v"]] = r["n"]
    for v in sorted(set(c_ok) | set(c_pf)):
        ok, pf = c_ok[v], c_pf[v]
        ratio = (ok / (ok + pf)) if (ok + pf) else 0
        print(f"{v:8s}  ok={ok:4d}  probe_fail={pf:4d}  ok_share={ratio:.2f}")
    conn.close()


if __name__ == "__main__":
    main()
