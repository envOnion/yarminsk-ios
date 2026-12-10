"""Check opaque sRGB pairs from the SwiftUI theme. Device checks still cover blending."""
from pathlib import Path
import re

THEME = Path(__file__).resolve().parents[1] / "Sources/DesignSystem/Tokens/Color+Theme.swift"


def luminance(rgb):
    def linear(channel):
        c = channel / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    r, g, b = map(linear, bytes.fromhex(rgb))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def check():
    values = dict(re.findall(r"static let (\w+) = guestRGB\(0x([\dA-Fa-f]{6})\)", THEME.read_text()))
    values["black"] = "000000"
    checks = [
        ("guestText", ("guestBackground", "guestSurface", "guestActive", "passGreen"), 4.5),
        ("guestDescription", ("guestSurface", "guestRaised"), 4.5),
        ("guestMuted", ("guestBackground", "guestSurface", "passGreen"), 4.5),
        ("guestAccent", ("guestBackground", "guestSurface", "guestRaised", "passGreen"), 4.5),
        ("guestOutline", ("guestBackground", "guestSurface", "guestRaised", "guestActive"), 3),
        ("passSage", ("passGreen", "guestSurface"), 3),
        ("black", ("passSage", "passSageHighContrast"), 4.5),
    ]
    failed = []
    for foreground, backgrounds, minimum in checks:
        for background in backgrounds:
            low, high = sorted(luminance(values[k]) for k in (foreground, background))
            ratio = (high + 0.05) / (low + 0.05)
            pair = f"{foreground} / {background}"
            print(f"{pair}: {ratio:.2f} (min {minimum})")
            if ratio < minimum:
                failed.append(pair)
    if failed:
        raise SystemExit("Insufficient contrast for " + ", ".join(failed))


if __name__ == "__main__":
    check()
