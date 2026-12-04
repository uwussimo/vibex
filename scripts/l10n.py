#!/usr/bin/env python3
"""Keeps Vibex/Resources/Localizable.xcstrings in step with the code.

  scripts/l10n.py sync                 After `make build`: adds every string the compiler found
                                       (SWIFT_EMIT_LOC_STRINGS) and drops ones no longer in the code.
  scripts/l10n.py missing <lang>       Prints the keys <lang> has no translation for, as JSON.
  scripts/l10n.py apply <lang> <file>  Merges translations from a JSON object {key: translation}. A translation
                                       may be {"one": ..., "few": ..., "many": ..., "other": ...} for a
                                       string with one count in it; <lang> may be "en" for the English forms.
  scripts/l10n.py check                Fails if any language misses a key or breaks a placeholder.
"""
import glob
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CATALOG = os.path.join(ROOT, "Vibex/Resources/Localizable.xcstrings")
STRINGSDATA = os.path.join(ROOT, "build/DerivedData/Build/Intermediates.noindex/Vibex.build/*/Vibex.build/Objects-normal/*/*.stringsdata")
LANGUAGES = ["ru", "uz", "es", "zh-Hans"]
PLACEHOLDER = re.compile(r"%(?:\d+\$)?(?:lld|ld|lf|d|f|@|%)")


def load():
    with open(CATALOG, encoding="utf-8") as f:
        return json.load(f)


def save(catalog):
    catalog["strings"] = dict(sorted(catalog["strings"].items(), key=lambda kv: kv[0].lower()))
    with open(CATALOG, "w", encoding="utf-8") as f:
        json.dump(catalog, f, ensure_ascii=False, indent=2, separators=(",", " : "))
        f.write("\n")


def used_keys():
    keys = set()
    files = glob.glob(STRINGSDATA)
    if not files:
        sys.exit("No .stringsdata found. Run `make build` first.")
    for path in files:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
        for entry in data.get("tables", {}).get("Localizable", []):
            keys.add(entry["key"])
    return keys


def translation(entry, lang):
    """The translated text; for plural variations, the "other" form."""
    localization = entry.get("localizations", {}).get(lang, {})
    unit = localization.get("stringUnit")
    if unit:
        return unit["value"]
    plural = localization.get("variations", {}).get("plural")
    if plural:
        return plural.get("other", {}).get("stringUnit", {}).get("value")
    return None


def plural_forms(entry, lang):
    plural = entry.get("localizations", {}).get(lang, {}).get("variations", {}).get("plural", {})
    return {form: v["stringUnit"]["value"] for form, v in plural.items()}


def sync():
    catalog = load()
    keys = used_keys()
    strings = catalog["strings"]
    added = [k for k in keys if k not in strings]
    removed = [k for k in strings if k not in keys]
    for k in added:
        strings[k] = {}
    for k in removed:
        del strings[k]
    save(catalog)
    print(f"{len(keys)} strings: {len(added)} added, {len(removed)} removed")
    for lang in LANGUAGES:
        missing = sum(1 for k, e in strings.items() if k and translation(e, lang) is None)
        print(f"  {lang}: {missing} untranslated")


def missing(lang):
    strings = load()["strings"]
    print(json.dumps({k: "" for k, e in strings.items() if translation(e, lang) is None}, ensure_ascii=False, indent=1))


def apply(lang, path):
    catalog = load()
    strings = catalog["strings"]
    with open(path, encoding="utf-8") as f:
        new = json.load(f)
    unknown = 0
    for key, value in new.items():
        if key not in strings:
            unknown += 1
            continue
        if not value:
            continue
        if isinstance(value, dict):
            localization = {"variations": {"plural": {form: {"stringUnit": {"state": "translated", "value": text}} for form, text in value.items()}}}
        else:
            localization = {"stringUnit": {"state": "translated", "value": value}}
        strings[key].setdefault("localizations", {})[lang] = localization
    save(catalog)
    print(f"{lang}: {len(new) - unknown} applied, {unknown} unknown keys skipped")


def placeholders(text):
    """The format specifiers, positions dropped and sorted: translations may reorder them."""
    return sorted(re.sub(r"\d+\$", "", p) for p in PLACEHOLDER.findall(text))


def check():
    strings = load()["strings"]
    problems = 0
    for key, entry in strings.items():
        if not key:  # Text("") has nothing to translate.
            continue
        expected = placeholders(key)
        for lang in LANGUAGES:
            value = translation(entry, lang)
            if value is None:
                problems += 1
                print(f"missing {lang}: {key!r}")
            else:
                forms = plural_forms(entry, lang) or {"": value}
                for form, text in forms.items():
                    # A plural form may spell the number out ("one" → "1 tab", "1 вкладка") or keep it.
                    found = placeholders(text)
                    if found != expected and not (form and found == [p for p in expected if p != "%lld"] + [] and "%lld" in expected):
                        problems += 1
                        print(f"placeholders {lang}/{form or '-'}: {key!r} -> {text!r}")
    print(f"{len(strings)} strings, {problems} problems")
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    command = sys.argv[1] if len(sys.argv) > 1 else "sync"
    if command == "sync":
        sync()
    elif command == "missing":
        missing(sys.argv[2])
    elif command == "apply":
        apply(sys.argv[2], sys.argv[3])
    elif command == "check":
        check()
    else:
        sys.exit(__doc__)
