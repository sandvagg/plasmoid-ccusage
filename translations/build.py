#!/usr/bin/env python3
"""Build GNU gettext .mo catalogs from translations/<lang>.json."""

import json
import struct
from pathlib import Path

DOMAIN = "plasma_applet_local.ccusage.daily"
ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "translations"
DEST = ROOT / "locale"


def build_mo(translations: dict[str, str], language: str) -> bytes:
    entries = {"": f"Content-Type: text/plain; charset=UTF-8\nLanguage: {language}\n"}
    entries.update(translations)
    items = sorted(entries.items(), key=lambda item: item[0].encode("utf-8"))
    n = len(items)
    orig_table_offset = 28
    trans_table_offset = 28 + 8 * n
    data_offset = trans_table_offset + 8 * n

    originals = b""
    orig_table = []
    pos = data_offset
    for msgid, _ in items:
        raw = msgid.encode("utf-8")
        orig_table.append((len(raw), pos))
        originals += raw + b"\0"
        pos += len(raw) + 1

    translated = b""
    trans_table = []
    for _, msgstr in items:
        raw = msgstr.encode("utf-8")
        trans_table.append((len(raw), pos))
        translated += raw + b"\0"
        pos += len(raw) + 1

    out = struct.pack("<7I", 0x950412DE, 0, n, orig_table_offset, trans_table_offset, 0, 0)
    for length, offset in orig_table:
        out += struct.pack("<2I", length, offset)
    for length, offset in trans_table:
        out += struct.pack("<2I", length, offset)
    out += originals + translated
    return out


def main() -> None:
    for source in sorted(SOURCE.glob("*.json")):
        language = source.stem
        translations = json.loads(source.read_text(encoding="utf-8"))
        target = DEST / language / "LC_MESSAGES" / f"{DOMAIN}.mo"
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(build_mo(translations, language))
        print(f"{target.relative_to(ROOT)}: {len(translations)} strings")


if __name__ == "__main__":
    main()
