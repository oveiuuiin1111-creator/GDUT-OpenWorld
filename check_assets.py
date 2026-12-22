from hashlib import sha256
from pathlib import Path
base = Path(__file__).resolve().parent
bad = []
for entry in (base / "assets.sha256").read_text(encoding="utf-8").splitlines():
    digest, name = entry.split("  ", 1)
    asset = base / name
    if not asset.is_file() or sha256(asset.read_bytes()).hexdigest() != digest:
        bad.append(name)
if bad:
    print("Missing or different:", len(bad), *bad[:10], sep="\n")
    raise SystemExit(1)
print("0.4.0 runtime assets verified")
