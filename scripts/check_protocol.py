#!/usr/bin/env python3
"""Valideer het Pleya-protocolcontract en zijn fixtures.

Twee controles, en ze vangen verschillende fouten:

1. Is openapi.yaml een geldig OpenAPI 3.1-document. Dat vangt een typefout in een
   pad, een verwijzing naar een schema dat niet bestaat, of een responsecode
   zonder inhoud.
2. Valideert elke fixture tegen het schema dat het manifest hem toewijst. Dat
   vangt het echte risico: een voorbeeld dat er goed uitziet maar niet klopt, en
   dat vervolgens als contracttest in twee implementaties terechtkomt.

De tweede controle draait met de lokale jsonschema. De eerste vraagt
openapi-spec-validator; ontbreekt die, dan wordt de controle overgeslagen met een
melding in plaats van stil door te gaan.
"""

from __future__ import annotations

import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PROTOCOL = ROOT / "docs" / "pleya-protocol" / "v1"
OPENAPI = PROTOCOL / "openapi.yaml"
EXAMPLES = PROTOCOL / "examples"
MANIFEST = EXAMPLES / "manifest.json"

PASS, FAIL, SKIP = "PASS", "FAIL", "SKIP"
failures = 0


def report(status: str, message: str) -> None:
    global failures
    if status == FAIL:
        failures += 1
    print(f"  {status}  {message}")


def load_openapi() -> dict:
    try:
        import yaml
    except ImportError:
        print("pyyaml ontbreekt; installeer het of draai dit script in de container", file=sys.stderr)
        raise SystemExit(2)
    with OPENAPI.open(encoding="utf-8") as handle:
        return yaml.safe_load(handle)


def check_structure(document: dict) -> None:
    print("\n==> openapi 3.1")
    try:
        from openapi_spec_validator import validate  # type: ignore
    except ImportError:
        report(SKIP, "openapi-spec-validator ontbreekt (scripts/check_protocol.sh draait hem in een container)")
        return
    try:
        validate(document)
    except Exception as error:  # noqa: BLE001 - de bibliotheek gooit eigen types
        report(FAIL, f"openapi.yaml is geen geldig 3.1-document: {error}")
        return
    report(PASS, f"openapi.yaml, {len(document['paths'])} paden")


def check_dangling_refs(document: dict) -> None:
    """Elke $ref moet ergens uitkomen. Een typefout hierin is anders pas zichtbaar
    wanneer een implementatie het schema probeert te gebruiken."""
    print("\n==> verwijzingen")
    known = set()
    for section in ("schemas", "parameters", "responses", "headers", "securitySchemes"):
        for name in document.get("components", {}).get(section, {}):
            known.add(f"#/components/{section}/{name}")

    missing = set()

    def walk(node) -> None:
        if isinstance(node, dict):
            ref = node.get("$ref")
            if isinstance(ref, str) and ref.startswith("#/") and ref not in known:
                missing.add(ref)
            for value in node.values():
                walk(value)
        elif isinstance(node, list):
            for value in node:
                walk(value)

    walk(document)
    if missing:
        for ref in sorted(missing):
            report(FAIL, f"verwijzing komt nergens uit: {ref}")
    else:
        report(PASS, f"alle verwijzingen komen uit, {len(known)} componenten")


def check_enum_markings(document: dict) -> None:
    """Elk enum-veld draagt x-unknown-safe.

    Hoofdstuk 3.2 van de specificatie zegt dat een waarde alleen bij een enum mag
    komen wanneer het veld unknown-safe is. Die eigenschap is niet af te lezen aan
    het schema zelf, dus een nieuw enum-veld zou hem stilzwijgend erven. Deze
    controle dwingt de keuze af op het moment dat het veld wordt toegevoegd.
    """
    print("\n==> enum-markering")
    unmarked, wrong_type, marked = [], [], 0

    def walk(node, path: str) -> None:
        nonlocal marked
        if isinstance(node, dict):
            if "enum" in node:
                if "x-unknown-safe" not in node:
                    unmarked.append(path)
                elif not isinstance(node["x-unknown-safe"], bool):
                    wrong_type.append(path)
                else:
                    marked += 1
            for key, value in node.items():
                walk(value, f"{path}/{key}")
        elif isinstance(node, list):
            for index, value in enumerate(node):
                walk(value, f"{path}/{index}")

    walk(document, "#")
    for path in unmarked:
        report(FAIL, f"enum zonder x-unknown-safe: {path}")
    for path in wrong_type:
        report(FAIL, f"x-unknown-safe is geen boolean: {path}")
    if not unmarked and not wrong_type:
        report(PASS, f"alle {marked} enums dragen x-unknown-safe")


def check_fixtures(document: dict) -> None:
    print("\n==> fixtures tegen het contract")
    from jsonschema import Draft202012Validator
    from jsonschema.exceptions import best_match
    from referencing import Registry, Resource
    from referencing.jsonschema import DRAFT202012

    resource = Resource.from_contents(document, default_specification=DRAFT202012)
    registry = Registry().with_resource("urn:pleya:openapi", resource)

    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    schemas = document["components"]["schemas"]

    listed = set()
    for entry in manifest["fixtures"]:
        name, schema_name = entry["file"], entry["schema"]
        listed.add(name)
        path = EXAMPLES / name

        if not path.exists():
            report(FAIL, f"{name} staat in het manifest maar bestaat niet")
            continue
        if schema_name not in schemas:
            report(FAIL, f"{name} verwijst naar het onbekende schema {schema_name}")
            continue

        validator = Draft202012Validator(
            {"$ref": f"urn:pleya:openapi#/components/schemas/{schema_name}"},
            registry=registry,
        )
        errors = sorted(validator.iter_errors(json.loads(path.read_text(encoding="utf-8"))), key=str)
        if errors:
            problem = best_match(errors)
            location = "/".join(str(part) for part in problem.absolute_path) or "(wortel)"
            report(FAIL, f"{name} tegen {schema_name}: {location}: {problem.message}")
        else:
            report(PASS, f"{name} tegen {schema_name}")

    # Een fixture die niemand toetst is erger dan geen fixture: hij wekt de indruk
    # gedekt te zijn.
    on_disk = {p.name for p in EXAMPLES.glob("*.json")} - {"manifest.json"}
    for orphan in sorted(on_disk - listed):
        report(FAIL, f"{orphan} staat niet in het manifest en wordt dus nergens getoetst")


def check_validator_bites(document: dict) -> None:
    """Een validator die nooit iets afkeurt bewijst niets.

    Deze controle voert drie fouten in die er plausibel uitzien en eist dat ze
    alle drie worden gevangen. Slaagt een van de drie, dan is de fixtureronde
    hierboven een geruststelling zonder dekking.
    """
    print("\n==> bijt de validator")
    from jsonschema import Draft202012Validator
    from referencing import Registry, Resource
    from referencing.jsonschema import DRAFT202012

    resource = Resource.from_contents(document, default_specification=DRAFT202012)
    registry = Registry().with_resource("urn:pleya:openapi", resource)

    def rejects(schema_name: str, payload: dict) -> bool:
        validator = Draft202012Validator(
            {"$ref": f"urn:pleya:openapi#/components/schemas/{schema_name}"},
            registry=registry,
        )
        return bool(list(validator.iter_errors(payload)))

    cases = [
        ("cacheomvang negatief", "ArtworkCacheStats", {"bytes": -1, "files": 0}),
        ("cacheaantal geen integer", "ArtworkCacheStats", {"bytes": 0, "files": 0.5}),
        ("cacheomvang met pad", "ArtworkCacheStats", {"bytes": 0, "files": 0, "path": "/media"}),
        ("cachepurge zonder bevestiging", "ArtworkCachePurgeRequest", {}),
        ("cachepurge verkeerde bevestiging", "ArtworkCachePurgeRequest", {"confirm": "PURGE"}),
        ("cachepurge met vrij pad", "ArtworkCachePurgeRequest", {"confirm": "purge", "path": "/media"}),
        ("ondertitels uit met een spoor", "PlaybackSubtitleSelection", {"mode": "off", "stream_id": "s"}),
        ("burn zonder spoor", "PlaybackSubtitleSelection", {"mode": "burn"}),
        ("onbekende ondertitelkeuze", "PlaybackSubtitleSelection", {"mode": "auto"}),
        ("ondertitelkeuze zonder versie", "PlaybackPlanRequest", {"item_id": "i", "subtitle": {"mode": "burn", "stream_id": "s"}}),
        ("audiokeuze zonder versie", "PlaybackPlanRequest", {"item_id": "i", "audio_stream_id": "a"}),
        ("een negatieve startpositie", "PlaybackPlanRequest",
         {"item_id": "01a15486-f53b-7001-a2c0-dad3c02bbd3a", "start_position_ms": -1}),
        ("een startpositie als tekst", "PlaybackPlanRequest",
         {"item_id": "01a15486-f53b-7001-a2c0-dad3c02bbd3a", "start_position_ms": "1:10:00"}),
        ("een kwaliteitscap zonder hoogte", "PlaybackPlanRequest",
         {"item_id": "01a15486-f53b-7001-a2c0-dad3c02bbd3a", "quality": {"max_video_bitrate_kbps": 2000}}),
        ("een onbekende kwaliteitsoptie", "PlaybackQuality",
         {"max_video_bitrate_kbps": 2000, "max_height": 720, "preset": "fast"}),
        ("een kwaliteitscap buiten bereik", "PlaybackQuality",
         {"max_video_bitrate_kbps": 0, "max_height": 720}),
        (
            "een Plex-veldnaam in plaats van de neutrale",
            "UserState",
            {"viewOffsetMs": 1830000, "watched": False, "play_count": 0,
             "updated_at": "2026-08-18T20:12:44Z"},
        ),
        (
            "een foutcode buiten de toegestane domeinen",
            "ErrorEnvelope",
            {"error": {"code": "plex.not_found", "message": "x", "retryable": False}},
        ),
        (
            "een code die de client zelf verzint en nooit over de lijn komt",
            "ErrorEnvelope",
            {"error": {"code": "client.transport", "message": "x", "retryable": True}},
        ),
        (
            "een versie zonder file_count",
            "Version",
            {"id": "x", "container": "mkv", "duration_ms": 1},
        ),
        (
            "een pogingskenmerk van minder dan 128 bits",
            "RefreshRequest",
            {"refresh_token": "rt_x", "attempt_id": "a" * 21},
        ),
        (
            "een pogingskenmerk buiten het base64url-alfabet",
            "RefreshRequest",
            {"refresh_token": "rt_x", "attempt_id": "a" * 21 + "="},
        ),
        (
            "een onbekend veld in een gesloten aanvraagbody",
            "WatchStateEvent",
            {"item_id": "x", "session_id": "s", "position_ms": 1,
             "occurred_at": "2026-08-21T20:00:00Z", "explicit_action": "none",
             "stream_session_id": "ss_1"},
        ),
        (
            "G1: een idempotentiesleutel van minder dan 16 tekens",
            "PrepareOperationRequest",
            {"capability": "startScan", "params": {}, "idempotency_key": "kort"},
        ),
        (
            "G1: een preview die de agent zelf aanlevert",
            "PrepareOperationRequest",
            {"capability": "startScan", "params": {}, "idempotency_key": "a" * 16,
             "preview": {"summary": "niets aan de hand"}},
        ),
        (
            "G1: een akkoord zonder preview_revision",
            "ApproveOperationRequest",
            {"webauthn": None},
        ),
        (
            "G1: een assertie met een onbekend veld",
            "WebAuthnAssertion",
            {"id": "x", "rawId": "x", "type": "public-key", "confirm": "yes",
             "response": {"clientDataJSON": "x", "authenticatorData": "x", "signature": "x"}},
        ),
        (
            "G1: een klasse buiten de vier",
            "OperationClass",
            "d",
        ),
        (
            "een verzonnen reden voor playback_started",
            "WatchStateEvent",
            {"item_id": "x", "session_id": "s", "position_ms": 1,
             "occurred_at": "2026-08-21T20:00:00Z",
             "explicit_action": "playback_started", "cause": "steal"},
        ),
    ]

    for description, schema_name, payload in cases:
        if rejects(schema_name, payload):
            report(PASS, f"afgekeurd zoals het hoort: {description}")
        else:
            report(FAIL, f"NIET afgekeurd: {description}")


def check_error_domains(document: dict) -> None:
    """De domeinlijst groeit per protocolvenster, dus hij moet twee kanten op meten.

    De afkeuringsronde hierboven bewijst dat het patroon iets tegenhoudt. Dat is
    de helft: een venster dat een domein toevoegt zonder het patroon te verruimen
    zou daar niet in opvallen, want `plex.not_found` blijft dan gewoon
    afgekeurd. Deze controle eist daarom van elk domein dat het contract erkent
    dat het er ook echt door komt.

    De lijst staat hier met opzet met de hand. Hem uit het patroon lezen zou hem
    met het patroon mee laten bewegen, en dan meet hij niets meer.
    """
    print("\n==> foutdomeinen")
    from jsonschema import Draft202012Validator
    from referencing import Registry, Resource
    from referencing.jsonschema import DRAFT202012

    resource = Resource.from_contents(document, default_specification=DRAFT202012)
    registry = Registry().with_resource("urn:pleya:openapi", resource)
    validator = Draft202012Validator(
        {"$ref": "urn:pleya:openapi#/components/schemas/ErrorEnvelope"},
        registry=registry,
    )

    # auth, library, playback, session en storage droegen v1 tot en met PS-9.
    # settings en server kwamen erbij met venster 1 (DEC-110, DEC-111).
    # job kwam erbij met venster 2 (DEC-138). operation kwam erbij met het
    # G1-venster (Roadmap C-05/S16, contractvoorstel hoofdstuk 7).
    expected = ["auth", "library", "playback", "session", "settings", "storage", "server", "job", "memory", "operation"]
    missing = []
    for domain in expected:
        payload = {"error": {"code": f"{domain}.iets", "message": "x", "retryable": False}}
        if list(validator.iter_errors(payload)):
            missing.append(domain)

    if missing:
        for domain in missing:
            report(FAIL, f"het contract erkent {domain} niet als foutdomein")
    else:
        report(PASS, f"alle {len(expected)} foutdomeinen komen door het patroon")


def check_list_limits(document: dict) -> None:
    """De pagineerde S19- en S20-lijsten delen de grens van hoofdstuk 8.

    catalog.ClampLimit brengt terug naar 500. Een eigen maximum van 200 in het
    schema noemt een aanvraag ongeldig die de server gewoon beantwoordt.
    """
    wanted = {"listCollections", "listCollectionItems", "listPlaylists", "listPlaylistItems", "listRatings"}
    found = set()
    for item in document["paths"].values():
        for operation in item.values():
            if not isinstance(operation, dict) or operation.get("operationId") not in wanted:
                continue
            refs = [p.get("$ref") for p in operation.get("parameters", [])]
            own = [p for p in operation.get("parameters", []) if p.get("name") == "limit"]
            if "#/components/parameters/Limit" in refs and not own:
                found.add(operation["operationId"])
    missing = sorted(wanted - found)
    if missing:
        report(FAIL, f"limit wijkt af van de gedeelde parameter op: {', '.join(missing)}")
    else:
        report(PASS, f"{len(wanted)} lijstoperaties gebruiken de gedeelde parameter Limit")


def main() -> int:
    document = load_openapi()
    check_structure(document)
    check_dangling_refs(document)
    check_enum_markings(document)
    check_fixtures(document)
    check_validator_bites(document)
    check_error_domains(document)
    check_list_limits(document)

    print()
    if failures:
        print(f"{failures} controle(s) gefaald")
        return 1
    print("contract en fixtures zijn in orde")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
