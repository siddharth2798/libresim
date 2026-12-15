#!/usr/bin/env python3
"""Put a public key into game/core/update/update_key.gd: write_update_key.py <update_key.gd> <PEM text>
(called by make_update_key.sh). Refuses anything that is not a public key."""
import re
import sys
from pathlib import Path


def main(argv) -> int:
    path, pem = Path(argv[0]), argv[1].strip() + "\n"
    if not re.fullmatch(r"-----BEGIN PUBLIC KEY-----\n[A-Za-z0-9+/=\n]+-----END PUBLIC KEY-----\n", pem):
        print("write_update_key: that is not a public key", file=sys.stderr)
        return 1
    text, n = re.subn(r'const PEM := "[^"]*"', lambda _m: 'const PEM := "%s"' % pem.replace("\n", "\\n"), path.read_text())
    if n != 1:
        print(f"write_update_key: no PEM line in {path}", file=sys.stderr)
        return 1
    path.write_text(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
