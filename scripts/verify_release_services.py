#!/usr/bin/env python3
"""Verify the signed Release archive contains real services and no mock services."""
import argparse
from pathlib import Path
import re
import subprocess


def run(*args: str) -> str:
    return subprocess.check_output(args, text=True)


def uuids(path: Path) -> set[str]:
    return set(re.findall(r"UUID: ([A-F0-9-]+)", run("xcrun", "dwarfdump", "--uuid", str(path))))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("archive", nargs="?", default="build/AppStore/YarMinsk-readiness-fixes.xcarchive")
    args = parser.parse_args()
    archive = Path(args.archive)
    app = archive / "Products/Applications/YarMinsk.app"
    binary = app / "YarMinsk"
    debug_symbols = archive / "dSYMs/YarMinsk.app.dSYM/Contents/Resources/DWARF/YarMinsk"
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(app)], check=True)
    binary_ids = uuids(binary)
    if not binary_ids or binary_ids != uuids(debug_symbols):
        raise SystemExit("The dSYM must match the signed app binary.")
    # Distribution binaries are stripped; use their matching dSYM for the complete symbol table.
    symbols = subprocess.check_output(
        ["xcrun", "swift-demangle"], input=run("xcrun", "nm", "-j", str(debug_symbols)), text=True
    )
    for name in ("MockAuthService", "MockDiscountService"):
        if name in symbols:
            raise SystemExit(f"Release contains a mock service: {name}")
    for name in ("FirebaseAuthService", "FirebaseDiscountService"):
        if name not in symbols:
            raise SystemExit(f"Release is missing a real service: {name}")
    print("Signed archive verified: real Firebase services present; mock auth and card services absent.")


if __name__ == "__main__":
    main()
