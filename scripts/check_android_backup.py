#!/usr/bin/env python3
"""Controleert dat Android niets van Pleya in een back-up of overdracht zet.

Gebruik: scripts/check_android_backup.py <AndroidManifest.xml> [...]

Geef liefst het samengevoegde manifest van een build: daarin staan ook de
bijdragen van plugins en van de buildvariant. Per manifest geldt:

- allowBackup staat uitdrukkelijk op false: geen cloudback-up, en op Android 11
  en ouder ook geen overdracht naar een ander toestel.
- dataExtractionRules wijst naar regels die voor cloudback-up en voor overdracht
  tussen toestellen elke opslagplek uitsluiten. Vanaf Android 12 geldt
  allowBackup niet meer voor die overdracht, dus daar doen alleen deze regels
  het werk. Elke plek moet apart genoemd zijn: `root` dekt de andere niet.
- er is geen eigen backupAgent, want die kan buiten de regels om werken.

De regels worden gelezen uit PLEYA_ANDROID_RES of anders uit
android/app/src/main/res.
"""

import os
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"
SECTIONS = ("cloud-backup", "device-transfer")
DOMAINS = (
    "root",
    "file",
    "database",
    "sharedpref",
    "external",
    "device_root",
    "device_file",
    "device_database",
    "device_sharedpref",
)
REPO = Path(__file__).resolve().parent.parent


def rule_errors(name: str, res: Path) -> list[str]:
    # Een variant als xml-v31 zou de regels op nieuwere toestellen vervangen.
    files = sorted(res.glob(f"xml*/{name}.xml"))
    if not files:
        return [f"regelbestand {name}.xml ontbreekt in {res}"]
    errors = []
    for file in files:
        label = f"{file.parent.name}/{file.name}"
        root = ET.parse(file).getroot()
        if root.tag != "data-extraction-rules":
            errors.append(f"{label}: hoofdelement is <{root.tag}>")
            continue
        for section in SECTIONS:
            found = root.findall(section)
            if len(found) != 1:
                errors.append(f"{label}: <{section}> staat er {len(found)} keer in, verwacht 1")
                continue
            if found[0].findall("include"):
                errors.append(f"{label}: <{section}> bevat een <include>")
            excluded = {e.get("domain") for e in found[0].findall("exclude") if e.get("path") == "."}
            missing = [d for d in DOMAINS if d not in excluded]
            if missing:
                errors.append(f"{label}: <{section}> sluit niet uit: {', '.join(missing)}")
    return errors


def manifest_errors(manifest: Path, res: Path) -> list[str]:
    app = ET.parse(manifest).getroot().find("application")
    if app is None:
        return ["geen <application> gevonden"]
    errors = []
    allow = app.get(f"{ANDROID}allowBackup")
    if allow != "false":
        errors.append(f"allowBackup is {allow or 'niet gezet'}, verwacht false")
    if app.get(f"{ANDROID}backupAgent"):
        errors.append("er is een backupAgent ingesteld")
    rules = app.get(f"{ANDROID}dataExtractionRules") or ""
    if rules.startswith("@xml/"):
        errors += rule_errors(rules.removeprefix("@xml/"), res)
    else:
        errors.append(f"dataExtractionRules is {rules or 'niet gezet'}")
    return errors


def main(paths: list[str]) -> int:
    if not paths:
        print(__doc__, file=sys.stderr)
        return 2
    res = Path(os.environ.get("PLEYA_ANDROID_RES") or REPO / "android/app/src/main/res")
    failed = False
    for path in paths:
        if not Path(path).is_file():
            errors = ["manifest bestaat niet"]
        else:
            errors = manifest_errors(Path(path), res)
        failed = failed or bool(errors)
        print(f"{'FOUT' if errors else 'OK'}: {path}")
        for error in errors:
            print(f"  - {error}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
