#!/usr/bin/env python3
"""Check all ru/en .strings keys, format placeholders and .stringsdict rules."""
from pathlib import Path
import plistlib
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
RESOURCES = ROOT / "WeatherDiploma" / "Resources"
SWIFT_ROOT = ROOT / "WeatherDiploma"

ENTRY = re.compile(r'^"((?:\\.|[^"\\])*)" = "((?:\\.|[^"\\])*)";$')
SOURCE_KEY = re.compile(r'L10n\.(?:tr|format)\("((?:\\.|[^"\\])*)"')
TOKEN = re.compile(r'%(?:\d+\$)?(?:\d+\.\d+)?[@df]')


def unescape(value: str) -> str:
    return value.replace(r'\n', '\n').replace(r'\"', '"').replace(r'\\', '\\')


def parse_strings(path: Path) -> dict[str, str]:
    result = {}
    for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("/*") or line.startswith("//"):
            continue
        match = ENTRY.fullmatch(line)
        if not match:
            raise ValueError(f"{path}:{number}: invalid .strings entry")
        key, value = map(unescape, match.groups())
        if key in result:
            raise ValueError(f"{path}:{number}: duplicate key: {key!r}")
        result[key] = value
    return result


def placeholders(value: str) -> list[str]:
    return sorted(re.sub(r'^%\d+\$', '%', token.group()) for token in TOKEN.finditer(value))


def main() -> int:
    translations = {
        language: parse_strings(RESOURCES / f"{language}.lproj" / "Localizable.strings")
        for language in ("ru", "en")
    }
    source_keys = set()
    for path in SWIFT_ROOT.rglob("*.swift"):
        source_keys.update(
            unescape(match.group(1))
            for match in SOURCE_KEY.finditer(path.read_text(encoding="utf-8"))
        )

    errors = []
    for language, values in translations.items():
        missing = source_keys - values.keys()
        unused = values.keys() - source_keys
        for key in sorted(missing):
            errors.append(f"{language}: missing {key!r}")
        for key in sorted(unused):
            errors.append(f"{language}: unused {key!r}")
        for key in source_keys & values.keys():
            if placeholders(key) != placeholders(values[key]):
                errors.append(f"{language}: mismatched format arguments for {key!r}")

        path = RESOURCES / f"{language}.lproj" / "Localizable.stringsdict"
        with path.open("rb") as stream:
            plurals = plistlib.load(stream)
        variants = plurals["city.count"]["cities"]
        required = {"one", "other"} if language == "en" else {"one", "few", "many", "other"}
        if not required.issubset(variants):
            errors.append(f"{language}: city.count missing {required - variants.keys()}")

        info = parse_strings(RESOURCES / f"{language}.lproj" / "InfoPlist.strings")
        if not {"CFBundleDisplayName", "NSLocationWhenInUseUsageDescription"}.issubset(info):
            errors.append(f"{language}: missing InfoPlist localization")

    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"PASS: {len(source_keys)} keys, ru/en strings, plural rules and InfoPlist.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
