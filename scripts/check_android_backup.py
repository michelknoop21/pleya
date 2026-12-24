#!/usr/bin/env python3
"""Controleert dat Android niets van Pleya in een back-up of overdracht zet.

Gebruik: scripts/check_android_backup.py <AndroidManifest.xml> [...]
         scripts/check_android_backup.py --apk <aapt2> <app.apk>

De eerste vorm leest een manifest, liefst het samengevoegde van een build:
daarin staan ook de bijdragen van plugins en van de buildvariant. De regels komen
dan uit PLEYA_ANDROID_RES of anders uit android/app/src/main/res. De tweede vorm
leest manifest en regels uit de gebouwde APK zelf; scripts/check_release_apk.sh
gebruikt die. Voor beide geldt:

- allowBackup staat uitdrukkelijk op false: geen cloudback-up, en op Android 11
  en ouder ook geen overdracht naar een ander toestel.
- dataExtractionRules wijst naar regels die voor cloudback-up en voor overdracht
  tussen toestellen elke opslagplek uitsluiten. Vanaf Android 12 geldt
  allowBackup niet meer voor die overdracht, dus daar doen alleen deze regels
  het werk. Elke plek moet apart genoemd zijn: `root` dekt de andere niet.
- verder staat er niets in die regels: Android wijst een bestand met een
  onbekend element of een attribuut te veel af, en dan geldt het niet.
- elke variant van de regels voldoet, want een kwalificatie als xml-v31 gaat op
  nieuwere toestellen voor.
- er is geen eigen backupAgent, want die kan buiten de regels om werken.
"""

import os
import re
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ANDROID = "{http://schemas.android.com/apk/res/android}"
# Android zoekt manifestattributen op nummer, dus in de APK doen wij dat ook.
ATTRIBUTE_IDS = {
    "0x0101027f": f"{ANDROID}backupAgent",
    "0x01010280": f"{ANDROID}allowBackup",
    "0x0101063e": f"{ANDROID}dataExtractionRules",
}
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


class Unreadable(Exception):
    """De invoer is niet te lezen, dus ook niet goed te keuren."""


def section_errors(section: ET.Element) -> list[str]:
    where = f"<{section.tag}>"
    errors = [f"{where} heeft een onverwacht attribuut {name}" for name in section.attrib]
    excluded = set()
    for rule in section:
        if rule.tag != "exclude":
            errors.append(f"{where} bevat een <{rule.tag}>, alleen <exclude> mag")
            continue
        if set(rule.attrib) != {"domain", "path"} or len(rule):
            found = ", ".join([*rule.attrib, *(f"<{child.tag}>" for child in rule)])
            errors.append(f"{where}: <exclude> moet precies domain en path hebben, niet: {found}")
            continue
        domain, path = rule.attrib["domain"], rule.attrib["path"]
        if domain not in DOMAINS:
            errors.append(f"{where}: onbekend domein '{domain}'")
        elif path != ".":
            errors.append(f"{where}: pad '{path}' bij {domain}, verwacht '.'")
        else:
            excluded.add(domain)
    missing = [d for d in DOMAINS if d not in excluded]
    if missing:
        errors.append(f"{where} sluit niet uit: {', '.join(missing)}")
    return errors


def rule_errors(root: ET.Element) -> list[str]:
    if root.tag != "data-extraction-rules":
        return [f"hoofdelement is <{root.tag}>"]
    errors = [f"onverwacht attribuut {name} op het hoofdelement" for name in root.attrib]
    errors += [f"onbekende sectie <{child.tag}>" for child in root if child.tag not in SECTIONS]
    for name in SECTIONS:
        found = root.findall(name)
        if len(found) != 1:
            errors.append(f"<{name}> staat er {len(found)} keer in, verwacht 1")
        for section in found:
            errors += section_errors(section)
    return errors


def parse_file(file: Path) -> ET.Element:
    try:
        return ET.parse(file).getroot()
    except (ET.ParseError, OSError) as error:
        raise Unreadable(f"{file.parent.name}/{file.name} is niet te lezen: {error}") from None


def source_rules(reference: str, res: Path) -> list[tuple[str, ET.Element]]:
    if not reference.startswith("@xml/"):
        raise Unreadable(f"dataExtractionRules is {reference}, verwacht @xml/...")
    name = reference.removeprefix("@xml/")
    files = sorted(res.glob(f"xml*/{name}.xml"))
    if not files:
        raise Unreadable(f"regelbestand {name}.xml ontbreekt in {res}")
    return [(f"{file.parent.name}/{file.name}", parse_file(file)) for file in files]


class Apk:
    """Leest een APK met aapt2. Een regel die we niet kennen is een fout."""

    def __init__(self, aapt2: str, apk: str):
        self.aapt2, self.apk = aapt2, apk

    def dump(self, *what: str) -> list[str]:
        command = [self.aapt2, "dump", *what, self.apk]
        try:
            result = subprocess.run(command, capture_output=True, encoding="utf-8", errors="replace")
        except OSError as error:
            raise Unreadable(f"aapt2 start niet: {error}") from None
        if result.returncode != 0:
            raise Unreadable(f"aapt2 dump {' '.join(what)} faalt: {(result.stderr or result.stdout).strip()}")
        return result.stdout.splitlines()

    def xml(self, path: str) -> ET.Element:
        root = None
        parents: list[tuple[int, ET.Element]] = []
        for line in self.dump("xmltree", "--file", path):
            text = line.lstrip(" ")
            depth = len(line) - len(text)
            element = re.fullmatch(r"E: (\S+) \(line=\d+\)", text)
            attribute = re.fullmatch(r"A: ([^=]+?)(?:\((0x[0-9a-f]+)\))?=(.*)", text)
            if element:
                node = ET.Element(element[1])
                while parents and parents[-1][0] >= depth:
                    parents.pop()
                if parents:
                    parents[-1][1].append(node)
                elif root is None:
                    root = node
                else:
                    raise Unreadable(f"{path}: twee hoofdelementen")
                parents.append((depth, node))
            elif attribute and parents:
                name, number, value = attribute.groups()
                quoted = re.fullmatch(r'"(.*)" \(Raw: "\1"\)', value)
                parents[-1][1].set(ATTRIBUTE_IDS.get(number, name), quoted[1] if quoted else value)
            elif not text.startswith("N: "):
                raise Unreadable(f"{path}: onbekende regel van aapt2: {line}")
        if root is None:
            raise Unreadable(f"{path} is leeg")
        return root

    def rules(self, reference: str) -> list[tuple[str, ET.Element]]:
        """Alle varianten van de regels, op resource-id: een releasebuild kort de
        paden in, dus aan de bestandsnaam is daar niets te zien."""
        found = []
        inside = False
        for line in self.dump("resources"):
            text = line.strip()
            if re.match(r"(Package|type|resource) ", text):
                inside = text.startswith("resource ") and f"@{text.split()[1]}" == reference
            elif inside:
                file = re.fullmatch(r"\((.*?)\) \(file\) (\S+) type=XML", text)
                if not file:
                    raise Unreadable(f"dataExtractionRules {reference} is geen gewoon XML-bestand: {text}")
                found.append((f"({file[1] or 'standaard'}) {file[2]}", self.xml(file[2])))
        if not found:
            raise Unreadable(f"geen regelbestand in de APK voor dataExtractionRules {reference}")
        return found


def manifest_errors(manifest: ET.Element, load_rules) -> list[str]:
    app = manifest.find("application")
    if app is None:
        return ["geen <application> gevonden"]
    errors = []
    allow = app.get(f"{ANDROID}allowBackup")
    if allow != "false":
        errors.append(f"allowBackup is {allow or 'niet gezet'}, verwacht false")
    if app.get(f"{ANDROID}backupAgent") is not None:
        errors.append("er is een backupAgent ingesteld")
    reference = app.get(f"{ANDROID}dataExtractionRules")
    if not reference:
        return [*errors, "dataExtractionRules is niet gezet"]
    try:
        for label, root in load_rules(reference):
            errors += [f"{label}: {error}" for error in rule_errors(root)]
    except Unreadable as error:
        errors.append(str(error))
    return errors


def report(path: str, load_manifest, load_rules) -> bool:
    try:
        errors = manifest_errors(load_manifest(), load_rules)
    except Unreadable as error:
        errors = [str(error)]
    print(f"{'FOUT' if errors else 'OK'}: {path}")
    for error in errors:
        print(f"  - {error}")
    return not errors


def main(args: list[str]) -> int:
    if args[:1] == ["--apk"] and len(args) == 3:
        apk = Apk(args[1], args[2])
        return 0 if report(args[2], lambda: apk.xml("AndroidManifest.xml"), apk.rules) else 1
    if not args or args[0].startswith("-"):
        print(__doc__, file=sys.stderr)
        return 2
    res = Path(os.environ.get("PLEYA_ANDROID_RES") or REPO / "android/app/src/main/res")
    good = [report(path, lambda: parse_file(Path(path)), lambda ref: source_rules(ref, res)) for path in args]
    return 0 if all(good) else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
