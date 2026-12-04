#!/usr/bin/env python3
"""Builds vibex.cc in every language from one template.

site/index.html is the page in English, with each visible string marked {{key|English text}}.
site/i18n/<lang>.json maps those keys to translations. The output is static HTML in docs/, which
Cloudflare Pages serves as it is: docs/index.html in English, docs/<path>/index.html for the rest.

  scripts/site.py           Builds every page. Fails if a translation is missing or stale.
  scripts/site.py strings   Prints the English strings as JSON, for translating.
"""
import html
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TEMPLATE = ROOT / "site" / "index.html"
I18N = ROOT / "site" / "i18n"
DOCS = ROOT / "docs"
ORIGIN = "https://vibex.cc"

# code: (html lang, url path, short label, own name, og locale). English first; it is the fallback.
LANGUAGES = {
    "en": ("en", "/", "EN", "English", "en_US"),
    "ru": ("ru", "/ru/", "RU", "Русский", "ru_RU"),
    "uz": ("uz", "/uz/", "UZ", "Oʻzbekcha", "uz_UZ"),
    "es": ("es", "/es/", "ES", "Español", "es_ES"),
    "zh": ("zh-Hans", "/zh/", "中文", "简体中文", "zh_CN"),
}

MARK = re.compile(r"\{\{([a-z0-9_.-]+)\|(.*?)\}\}", re.S)
SPECIAL = re.compile(r"\{\{@([a-z]+)\}\}")
# Sent to visitors of the English page whose browser prefers a language we have, like the app does:
# the first of their languages that Vibex has, English when none is. A choice from the menu wins.
REDIRECT = """<script>(()=>{try{if(localStorage.getItem('vibex-lang'))return}catch(e){return}
const to={ru:'/ru/',uz:'/uz/',es:'/es/',zh:'/zh/'};
for(const l of navigator.languages||[navigator.language||'']){const p=l.toLowerCase().split('-');
if(p[0]==='en')return;
if(p[0]==='zh'&&p.some(x=>['hant','tw','hk','mo'].includes(x)))continue;
if(p[0]==='uz'&&p.includes('cyrl'))continue;
if(to[p[0]]){location.replace(to[p[0]]+location.hash);return}}})()</script>"""


def english():
    strings = {}
    for key, text in MARK.findall(TEMPLATE.read_text(encoding="utf-8")):
        if key in strings and strings[key] != text:
            sys.exit(f"{key} has two different English texts")
        strings[key] = text
    return strings


def placeholders(text):
    """Tags and entities, which a translation must keep (their order may change)."""
    return sorted(re.findall(r"</?[a-z]+[^>]*>|&[a-z]+;", text))


def build():
    template = TEMPLATE.read_text(encoding="utf-8")
    source = english()
    problems = []
    for code, (lang, path, label, name, locale) in LANGUAGES.items():
        if code == "en":
            strings = source
        else:
            strings = json.loads((I18N / f"{code}.json").read_text(encoding="utf-8"))
            for key in source:
                if key not in strings:
                    problems.append(f"{code}: missing {key}")
                elif placeholders(strings[key]) != placeholders(source[key]):
                    problems.append(f"{code}: {key} changes the markup: {strings[key]!r}")
            for key in strings.keys() - source.keys():
                problems.append(f"{code}: {key} is no longer on the page")

        def special(match):
            what = match.group(1)
            if what == "lang":
                return lang
            if what == "locale":
                return locale
            if what == "url":
                return ORIGIN + path
            if what == "label":
                return label
            if what == "redirect":
                return REDIRECT if code == "en" else ""
            if what == "alternates":
                links = [f'<link rel="alternate" hreflang="{l}" href="{ORIGIN}{p}">' for l, p, *_ in LANGUAGES.values()]
                links.append(f'<link rel="alternate" hreflang="x-default" href="{ORIGIN}/">')
                return "\n".join(links)
            if what == "menu":
                return "".join(
                    f'<a href="{p}" hreflang="{l}" lang="{l}" data-lang="{c}"'
                    + (' aria-current="page"' if c == code else "")
                    + f">{html.escape(n)}</a>"
                    for c, (l, p, _, n, _) in LANGUAGES.items()
                )
            sys.exit(f"unknown {{{{@{what}}}}}")

        page = MARK.sub(lambda m: strings.get(m.group(1), m.group(2)), template)
        page = SPECIAL.sub(special, page)
        out = DOCS / path.strip("/") / "index.html"
        out.parent.mkdir(parents=True, exist_ok=True)
        out.write_text(page, encoding="utf-8")
    if problems:
        print(*problems, sep="\n")
        sys.exit(1)
    print(f"Built {', '.join(LANGUAGES)}: {len(source)} strings each.")


if __name__ == "__main__":
    if sys.argv[1:] == ["strings"]:
        print(json.dumps(english(), ensure_ascii=False, indent=1))
    else:
        build()
