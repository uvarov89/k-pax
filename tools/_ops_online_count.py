#!/usr/bin/env python3
"""Print online session summary from panel in-memory via /internal is private;
approximate from recent session posts is hard. Use sqlite + curl status text."""
import re
import urllib.request

html = urllib.request.urlopen("http://127.0.0.1:8787/status", timeout=10).read().decode(
    "utf-8", "replace"
)
# strip tags lightly
text = re.sub(r"<[^>]+>", "\n", html)
lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
for ln in lines:
    if any(
        k in ln.lower()
        for k in (
            "подключ",
            "работа",
            "недоступ",
            "герман",
            "финл",
            "болгар",
            "exit",
            "front",
            "онлайн",
            "down",
            "ok",
        )
    ):
        print(ln)
