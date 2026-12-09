#!/usr/bin/env python3
"""Render separate public policy pages from the app's bundled documents."""
import argparse
import html
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parent.parent
PUBLIC = ROOT / "AppStore/Support/public"
CONTENT = ROOT / "Resources/Content"
POLICIES = (
    ("privacy.html", "app-privacy", "Политика приватности", "ru"),
    ("confidentiality.html", "privacy-policy", "Политика конфиденциальности", "ru"),
)
NAVIGATION = '<nav aria-label="Разделы сайта"><a href="/">Поддержка</a><a href="/privacy.html">Политика приватности</a><a href="/confidentiality.html">Политика конфиденциальности</a></nav>'
STYLE = """body{margin:0;background:#121916;color:#f7f8f7;font:17px/1.65 -apple-system,BlinkMacSystemFont,\"Segoe UI\",sans-serif}main{max-width:780px;margin:auto;padding:40px 24px 70px}header{display:flex;align-items:center;gap:18px;margin-bottom:32px}header img{width:80px;height:80px;border-radius:20px}h1{font-size:32px;line-height:1.2;margin:0}h2{font-size:23px;margin-top:32px}p{white-space:pre-line;overflow-wrap:anywhere}a{color:#84cba2}nav{display:flex;gap:24px;flex-wrap:wrap;margin:24px 0}footer{margin-top:48px;color:#b3bdb7;font-size:14px}.lead{font-size:20px;color:#dbe9e0}.date{color:#b3bdb7}"""
FOOTER = '<footer>ООО «Ярфест» · УНП 193348070<br>Минск, ул. Володарского, 18 · <a href="tel:+375291455531">+375 29 145-55-31</a><br><a href="mailto:kalyannaviesd@gmail.com">kalyannaviesd@gmail.com</a></footer>'


def linked_text(value: str) -> str:
    """Escape document text, making its existing URLs and contact email usable."""
    escaped = html.escape(value, quote=True)
    def link_url(match: re.Match) -> str:
        url = match[0].rstrip(".,;:!?")
        punctuation = match[0][len(url):]
        return f'<a href="{url}">{url}</a>{punctuation}'

    escaped = re.sub(r"https?://[^\s<]+", link_url, escaped)
    return escaped.replace("kalyannaviesd@gmail.com", '<a href="mailto:kalyannaviesd@gmail.com">kalyannaviesd@gmail.com</a>')


def render(resource: str, title: str, language: str) -> str:
    document = json.loads((CONTENT / f"{resource}.json").read_text())
    sections = "\n".join(
        f'<section lang="{language}"><h2>{html.escape(section["title"])}</h2><p>{linked_text(section["text"])}</p></section>'
        for section in document["sections"]
    )
    return f'''<!doctype html>
<html lang="ru">
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>{title} — Яр Минск</title><style>{STYLE}</style></head>
<body><main>
<header><img src="icon.png" alt="Иконка Яр Минск"><h1>{title}</h1></header>
{NAVIGATION}
<p class="date">{html.escape(document["effectiveDate"])}</p>
{sections}
{FOOTER}
</main></body></html>
'''


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail if generated pages or support links are stale")
    args = parser.parse_args()
    stale = []
    for filename, resource, title, language in POLICIES:
        path = PUBLIC / filename
        expected = render(resource, title, language)
        if args.check:
            if not path.exists() or path.read_text() != expected:
                stale.append(str(path.relative_to(ROOT)))
        else:
            path.write_text(expected)
    index = PUBLIC / "index.html"
    support = index.read_text()
    updated = re.sub(r"<nav\b[^>]*>.*?</nav>", NAVIGATION, support, count=1, flags=re.DOTALL)
    updated = updated.replace('<p><a href="/privacy.html">Политика конфиденциальности приложения</a></p>', '<p><a href="/privacy.html">Политика приватности</a><br><a href="/confidentiality.html">Политика конфиденциальности</a></p>')
    if args.check:
        if support != updated or NAVIGATION not in support:
            stale.append(str(index.relative_to(ROOT)))
    else:
        index.write_text(updated)
    if stale:
        raise SystemExit("Stale policy pages: " + ", ".join(stale))
    print("Policy pages and support links are current.")


if __name__ == "__main__":
    main()
