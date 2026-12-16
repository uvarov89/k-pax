#!/usr/bin/env python3
"""Local TCP hop on the RU front.

Each front outbound dials 127.0.0.1. The hop tries the panel relay first,
then the exit directly, and remembers the last path that accepted TCP.
Reality stays end-to-end: this only splices bytes.
"""
from __future__ import annotations

import asyncio
import time

LISTEN = "127.0.0.1"
CONNECT_TIMEOUT = 4.5
STICKY_SEC = 20.0

# local port -> ordered upstreams (host, port)
HOPS = {
    39443: (("relay", "77.221.154.107", 28443), ("direct", "31.77.116.51", 443)),
    39444: (("relay", "77.221.154.107", 28444), ("direct", "144.31.169.6", 443)),
    39445: (("relay", "77.221.154.107", 28445), ("direct", "2.26.225.213", 443)),
    39446: (("relay", "77.221.154.107", 28446), ("direct", "79.124.7.111", 443)),
}

_sticky: dict[int, tuple[str, float]] = {}


def ordered(port: int):
    paths = list(HOPS[port])
    hit = _sticky.get(port)
    if hit and time.time() - hit[1] <= STICKY_SEC:
        paths.sort(key=lambda item: 0 if item[0] == hit[0] else 1)
    return paths


async def splice(reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        while True:
            data = await reader.read(65536)
            if not data:
                break
            writer.write(data)
            await writer.drain()
    except Exception:
        pass
    finally:
        try:
            writer.close()
            await writer.wait_closed()
        except Exception:
            pass


async def open_upstream(port: int):
    last_err = None
    for name, host, uport in ordered(port):
        try:
            conn = await asyncio.wait_for(
                asyncio.open_connection(host, uport),
                timeout=CONNECT_TIMEOUT,
            )
            _sticky[port] = (name, time.time())
            return conn
        except Exception as exc:
            last_err = exc
    raise last_err or OSError("no upstream")


async def handle(port: int, reader: asyncio.StreamReader, writer: asyncio.StreamWriter) -> None:
    try:
        up_reader, up_writer = await open_upstream(port)
    except Exception:
        writer.close()
        try:
            await writer.wait_closed()
        except Exception:
            pass
        return
    await asyncio.gather(
        splice(reader, up_writer),
        splice(up_reader, writer),
    )


async def serve(port: int) -> None:
    server = await asyncio.start_server(
        lambda r, w: handle(port, r, w),
        LISTEN,
        port,
        reuse_address=True,
        backlog=1024,
    )
    async with server:
        await server.serve_forever()


async def main() -> None:
    await asyncio.gather(*(serve(port) for port in HOPS))


if __name__ == "__main__":
    asyncio.run(main())
