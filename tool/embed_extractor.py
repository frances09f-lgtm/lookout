#!/usr/bin/env python3
"""Embed assets/js/price_extract.js into Dart.

The extractor has to run in a background Flutter isolate, where the asset
bundle is not reliably reachable, so the app ships it as a Dart string. This
script is the only writer of that string: `flutter test` compares the two files
and fails when they drift apart.

    python3 tool/embed_extractor.py           # rewrite lib/services/price_extract_js.dart
    python3 tool/embed_extractor.py --check    # exit 1 if it is out of date
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
SOURCE = ROOT / "assets" / "js" / "price_extract.js"
TARGET = ROOT / "lib" / "services" / "price_extract_js.dart"

HEADER = """// GENERATED FILE - do not edit by hand.
//
// Source: assets/js/price_extract.js (tested by test/js/extractor.test.mjs with
// real page snippets in a real DOM). Regenerate with:
//     python3 tool/embed_extractor.py
//
// The extractor is embedded instead of loaded from the asset bundle because a
// background check runs in a separate Flutter isolate, where the asset bundle
// is not reliably available.
library;

const String priceExtractorJs = r'''
"""

FOOTER = """''';
"""


def render() -> str:
    source = SOURCE.read_text(encoding="utf-8")
    if "'''" in source:
        raise SystemExit("the extractor must not contain a triple single quote")
    return HEADER + source.rstrip("\n") + "\n" + FOOTER


def main() -> int:
    wanted = render()
    current = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""
    if "--check" in sys.argv:
        if current != wanted:
            print("lib/services/price_extract_js.dart is out of date; run tool/embed_extractor.py")
            return 1
        print("embedded extractor is up to date")
        return 0
    TARGET.write_text(wanted, encoding="utf-8")
    print(f"wrote {TARGET.relative_to(ROOT)} ({len(wanted)} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
