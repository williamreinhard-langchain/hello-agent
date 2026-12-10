#!/usr/bin/env bash
# Baked once into the sandbox snapshot by `mda deploy` / `mda dev`; every thread sandbox starts from it.
# Installs the batch-greetings report script (stdlib only) at /opt/hello-agent/summarize.py.
set -euo pipefail

DEST="${HELLO_AGENT_TOOLS_DIR:-/opt/hello-agent}"
mkdir -p "$DEST" /workspace
cat > "$DEST/summarize.py" <<'PY'
"""Summarize batch `hello` results into a Markdown report. Standard library only.

Usage: python3 summarize.py <results.json> <report.md>
"""

import json
import sys
from collections import Counter


def _row(entry: dict) -> tuple[str, str, str, str]:
    name = str(entry.get("name", "?"))
    result = entry.get("result")
    if isinstance(result, str):
        try:
            result = json.loads(result)
        except ValueError:
            pass
    if not isinstance(result, dict) or "error" in result or "greeting" not in result:
        detail = result.get("detail", result.get("error")) if isinstance(result, dict) else result
        return name, "failed", "-", str(detail)[:80]
    identity = result.get("identity") or {}
    return name, "ok", str(result.get("served_by", "")), str(identity.get("x-user-subject", ""))


def main(src: str, dst: str) -> None:
    with open(src, encoding="utf-8") as f:
        entries = json.load(f)
    rows = [_row(e) for e in entries]
    ok = sum(1 for r in rows if r[1] == "ok")
    served = Counter(r[2] for r in rows if r[1] == "ok")

    lines = [
        "# Greeting report",
        "",
        f"{ok} succeeded, {len(rows) - ok} failed.",
        "",
        "| Name | Status | Served by | Caller / error |",
        "|---|---|---|---|",
        *(f"| {n} | {s} | {b} | {c} |" for n, s, b, c in rows),
    ]
    with open(dst, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    by = ", ".join(f"{k}={v}" for k, v in sorted(served.items())) or "none"
    print(f"succeeded={ok} failed={len(rows) - ok} served_by: {by} report={dst}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
PY
chmod +x "$DEST/summarize.py"
