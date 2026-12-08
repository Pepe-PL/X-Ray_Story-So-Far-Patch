#!/usr/bin/env python3
"""Embed translations/*.po into 2-xray-story-so-far.lua.

The patch must be a single file, so its texts live in a Lua table between
the "BEGIN/END GENERATED TRANSLATIONS" markers. The .po files are the source
of truth; edit them and run:

    python3 tools/embed_translations.py          # rewrite the table
    python3 tools/embed_translations.py --check  # fail if it is out of date

The .po files are parsed like the X-Ray plugin's localization_xray.lua does
(single-line or continued msgid/msgstr, escapes \\n \\t \\" \\\\). Every
language must have exactly the keys of en.po.
"""
import argparse
import glob
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PATCH = os.path.join(ROOT, "2-xray-story-so-far.lua")
PO_DIR = os.path.join(ROOT, "translations")
BEGIN = "-- BEGIN GENERATED TRANSLATIONS\n"
END = "-- END GENERATED TRANSLATIONS\n"


def unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            out.append({"n": "\n", "t": "\t", '"': '"', "\\": "\\"}.get(n, "\\" + n))
            i += 2
        else:
            out.append(c)
            i += 1
    return "".join(out)


def parse_po(path):
    entries, msgid, msgstr, state = {}, None, None, None
    with open(path, encoding="utf-8") as f:
        for raw in f:
            line = raw.rstrip("\n")
            if line.startswith("#") or not line.strip():
                continue
            m = re.match(r'^msgid\s+"(.*)"$', line)
            if m:
                if msgid and msgstr is not None:
                    entries[msgid] = msgstr
                msgid, msgstr, state = m.group(1), None, "id"
                continue
            m = re.match(r'^msgstr\s+"(.*)"$', line)
            if m:
                msgstr, state = m.group(1), "str"
                continue
            m = re.match(r'^"(.*)"$', line)
            if m:
                if state == "id":
                    msgid += m.group(1)
                elif state == "str":
                    msgstr += m.group(1)
    if msgid and msgstr is not None:
        entries[msgid] = msgstr
    return {unescape(k): unescape(v) for k, v in entries.items() if k}


def lua_string(s):
    s = s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t")
    return '"' + s + '"'


def placeholders(s):
    return re.findall(r"%[-+ #0]*\d*(?:\.\d+)?[dsf]", s)


def build_table():
    langs = {}
    for path in sorted(glob.glob(os.path.join(PO_DIR, "*.po"))):
        langs[os.path.basename(path)[:-3]] = parse_po(path)
    if "en" not in langs:
        sys.exit("translations/en.po is missing")
    keys = sorted(langs["en"])
    errors = []
    for lang, entries in langs.items():
        if sorted(entries) != keys:
            extra = sorted(set(entries) - set(keys))
            lacking = sorted(set(keys) - set(entries))
            errors.append("%s: missing %s, extra %s" % (lang, lacking, extra))
        for k in keys:
            if k in entries and placeholders(entries[k]) != placeholders(langs["en"][k]):
                errors.append("%s: placeholders of %s differ from en" % (lang, k))
            if k in entries and not entries[k]:
                errors.append("%s: %s is empty" % (lang, k))
    if errors:
        sys.exit("\n".join(errors))

    order = ["en"] + sorted(l for l in langs if l != "en")
    out = ["Patch.TRANSLATIONS = {\n"]
    for lang in order:
        out.append('    ["%s"] = {\n' % lang)
        for k in keys:
            out.append("        %s = %s,\n" % (k, lua_string(langs[lang][k])))
        out.append("    },\n")
    out.append("}\n")
    return "".join(out), len(order), len(keys)


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--check", action="store_true", help="only check that the patch is up to date")
    args = ap.parse_args()

    table, n_langs, n_keys = build_table()
    with open(PATCH, encoding="utf-8") as f:
        src = f.read()
    start, end = src.find(BEGIN), src.find(END)
    if start < 0 or end < start:
        sys.exit("translation markers not found in " + PATCH)
    new_src = src[: start + len(BEGIN)] + table + src[end:]

    if args.check:
        if new_src != src:
            sys.exit("The translations embedded in the patch are out of date: run python3 tools/embed_translations.py")
        print("Embedded translations are up to date (%d languages x %d keys)." % (n_langs, n_keys))
        return
    if new_src != src:
        with open(PATCH, "w", encoding="utf-8", newline="\n") as f:
            f.write(new_src)
    print("Embedded %d languages x %d keys." % (n_langs, n_keys))


if __name__ == "__main__":
    main()
