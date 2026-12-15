#!/usr/bin/env python3
"""Make the web pages of the privacy policy and terms of use.

Google Play needs a public link to the privacy policy (Store presence >
App content), and, for traders, one to the terms. The game shows the same text
in Settings, from content/legal/*.md; this turns those files into two plain
HTML pages to host anywhere public (not a PDF, not behind a sign-in).

    python3 tools/legal_pages.py [--out DIR] [--developer NAME] [--email ADDRESS]
                                 [--crash-reports]

--developer and --email default to [canopy] legal/developer and legal/email in
project.godot (the same values the game uses). Left empty, the pages say
"the developer named on its Google Play page", as the game does.
--crash-reports keeps the crash-report sections: use it only when the store
build has Sentry or Crashlytics keys (SENTRY_DSN / FIREBASE_ANDROID_CONFIG),
so the web page matches what the game says in that build.
"""
import argparse
import html
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAMES = {"privacy-policy": "Privacy policy", "terms-of-use": "Terms of use"}


def setting(key: str) -> str:
    text = (ROOT / "project.godot").read_text()
    m = re.search(r"^\[canopy\]$(.*?)(?=^\[|\Z)", text, re.M | re.S)
    if not m:
        return ""
    v = re.search(r"^" + re.escape(key) + r'="(.*)"$', m.group(1), re.M)
    return v.group(1) if v else ""


def keep_variant(text: str, variant: str) -> str:
    """Same rule as SettingsScreen.keep_variant in the game."""
    out, block = [], ""
    for line in text.split("\n"):
        t = line.strip()
        if t.startswith("<!-- /") and t.endswith("-->"):
            block = ""
            continue
        if t.startswith("<!-- ") and t.endswith("-->"):
            block = t[5:-3].strip()
            continue
        if block in ("", variant):
            out.append(line)
    return "\n".join(out)


def inline(s: str) -> str:
    s = html.escape(s)
    s = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", s)
    s = re.sub(r"(https://[^\s<)]+[^\s<).,:;])", r'<a href="\1">\1</a>', s)
    s = re.sub(r"\b([\w.+-]+@[\w-]+\.[\w.-]+\w)\b", r'<a href="mailto:\1">\1</a>', s)
    return s


def to_html(md: str, title: str, other: tuple) -> str:
    body, in_list = [], False
    for line in md.split("\n"):
        if line.startswith("- "):
            if not in_list:
                body.append("<ul>")
                in_list = True
            body.append(f"<li>{inline(line[2:])}</li>")
            continue
        if in_list:
            body.append("</ul>")
            in_list = False
        if line.startswith("# "):
            body.append(f"<h1>{inline(line[2:])}</h1>")
        elif line.startswith("## "):
            body.append(f"<h2>{inline(line[3:])}</h2>")
        elif line.strip():
            body.append(f"<p>{inline(line)}</p>")
    if in_list:
        body.append("</ul>")
    nav = f'<p class="nav"><a href="{other[0]}.html">{other[1]}</a></p>'
    return f"""<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Canopy Crossing: {html.escape(title.lower())}</title>
<style>
  body {{ font: 17px/1.6 system-ui, -apple-system, "Segoe UI", Roboto, sans-serif; color: #17301f; background: #f6faf3; margin: 0; }}
  main {{ max-width: 760px; margin: 0 auto; padding: 32px 20px 64px; }}
  h1 {{ font-size: 30px; line-height: 1.2; color: #0f5132; }}
  h2 {{ font-size: 21px; margin-top: 32px; color: #0f5132; }}
  a {{ color: #0b6b3a; }}
  .nav {{ margin-top: 40px; font-size: 15px; }}
</style>
</head>
<body>
<main>
{chr(10).join(body)}
{nav}
</main>
</body>
</html>
"""


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default=str(ROOT / "build" / "legal"))
    ap.add_argument("--developer", default=setting("legal/developer"))
    ap.add_argument("--email", default=setting("legal/email"))
    ap.add_argument("--crash-reports", action="store_true")
    a = ap.parse_args()
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    # until they're set, the same wording the game shows (settings_screen.gd)
    dev = a.developer or "the developer named on its Google Play page"
    email = a.email or "the contact email on the game's Google Play page"
    for name, title in NAMES.items():
        md = (ROOT / "content" / "legal" / f"{name}.md").read_text()
        md = keep_variant(md, "crash" if a.crash_reports else "nocrash")
        md = md.replace("{developer}", dev).replace("{email}", email)
        other = next((n, t) for n, t in NAMES.items() if n != name)
        (out / f"{name}.html").write_text(to_html(md, title, other))
        print(f"wrote {out / (name + '.html')}")
    if not (a.developer and a.email):
        print("NOTE: no developer name or support email yet: the pages point to the game's Google Play page, as the game does. "
              "Set [canopy] legal/developer and legal/email in project.godot (the game uses them too) or pass --developer/--email.")


if __name__ == "__main__":
    main()
