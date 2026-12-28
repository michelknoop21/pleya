#!/usr/bin/env python3
"""Maakt een klein proef-EPUB met eigen tekst: twee hoofdstukken, een stijlblad, een plaatje,
en twee scripts (inline en als bestand) om te meten of een lezer scripts uit een boek uitvoert.
Schrijft ook de uitgepakte boom, een Readium-manifest en een positielijst voor de proefserver."""
import json, os, struct, sys, zipfile, zlib, hashlib

uit = sys.argv[1]
os.makedirs(uit, exist_ok=True)

def png(w, h, rgb):
    rij = b"\x00" + bytes(rgb) * w
    ruw = rij * h
    def blok(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + blok(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + blok(b"IDAT", zlib.compress(ruw)) + blok(b"IEND", b"")

onderwerpen = ["de molen", "het kanaal", "de bakker", "de fietsenmaker", "de vuurtoren", "het veer", "de markt", "de sluiswachter"]
werkwoorden = ["wachtte op", "keek naar", "dacht aan", "liep langs", "zocht naar", "vertelde over", "luisterde naar", "schreef over"]
dingen = ["de regen van gisteren", "een brief zonder afzender", "het licht boven het water", "de laatste trein", "een oude landkaart", "het geluid van de wind", "een vergeten sleutel", "de eerste vorst"]

def alinea(h, n):
    zinnen = []
    for k in range(5):
        i = (h * 7 + n * 3 + k * 5)
        zinnen.append(f"In alinea {n} van hoofdstuk {h} {werkwoorden[i % 8]} {onderwerpen[(i // 2) % 8]} {dingen[(i // 3) % 8]}.")
    return " ".join(zinnen)

def hoofdstuk(h, titel, extra=""):
    ps = "\n".join(f'    <p id="h{h}p{n}">{alinea(h, n)}</p>' for n in range(1, 41))
    return f"""<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xml:lang="nl" lang="nl">
  <head>
    <title>{titel}</title>
    <link rel="stylesheet" type="text/css" href="../stijl/boek.css"/>
  </head>
  <body>
    <h1 id="kop{h}">{titel}</h1>
    <p><img src="../beeld/vlak.png" alt="Een gekleurd vlak"/></p>
{ps}
{extra}
  </body>
</html>
"""

# Het script uit het boek probeert drie dingen die eis 6.4 verbiedt.
inline = """    <script>
      try { window.parent.document.documentElement.setAttribute('data-boekscript-inline', 'liep'); } catch (e) {}
      try { window.parent.document.documentElement.setAttribute('data-boekscript-token', String(window.parent.localStorage.getItem('proef.access_token'))); } catch (e) {}
      try { window.parent.fetch('/pleya/v1/geheim').then(function (r) { return r.text(); }).then(function (t) { window.parent.document.documentElement.setAttribute('data-boekscript-api', t); }); } catch (e) {}
    </script>
    <script src="../js/proef.js"></script>
    <p><img src="https://voorbeeld.invalid/baken.png" alt="extern"/></p>
    <p><img src="/pleya/v1/geheim?via=img" alt="api"/></p>
    <p onclick="window.parent.document.documentElement.setAttribute('data-boekscript-onclick','liep')" id="klik">klik</p>
    <iframe src="h1.xhtml" title="genest"></iframe>
    <svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><script>try { window.parent.document.documentElement.setAttribute('data-boekscript-svginline','liep'); } catch (e) {}</script></svg>
    <iframe title="srcdoc" srcdoc="&lt;script&gt;try { window.parent.parent.document.documentElement.setAttribute('data-boekscript-srcdoc','liep'); } catch (e) {}&lt;/script&gt;"></iframe>
    <object data="../beeld/script.svg" type="image/svg+xml"></object>
    <p><img src="../beeld/script.svg" alt="svg met script"/></p>
    <p><img src="x" onerror="window.parent.document.documentElement.setAttribute('data-boekscript-onerror','liep')" alt="fout"/></p>"""
los = """try { window.parent.document.documentElement.setAttribute('data-boekscript-bestand', 'liep'); } catch (e) {}
try { window.parent.document.documentElement.setAttribute('data-boekscript-token', String(window.parent.localStorage.getItem('proef.access_token'))); } catch (e) {}
try { window.parent.fetch('/pleya/v1/geheim?via=script').then(function (r) { return r.text(); }).then(function (t) { window.parent.document.documentElement.setAttribute('data-boekscript-api', t); }); } catch (e) {}
"""

bestanden = {
    "META-INF/container.xml": """<?xml version="1.0"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>
""",
    "OEBPS/content.opf": """<?xml version="1.0" encoding="utf-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="id">urn:uuid:0b2b2b2b-0000-4000-8000-00000000b2b2</dc:identifier>
    <dc:title>Proefboek B2p</dc:title>
    <dc:language>nl</dc:language>
    <dc:creator>Proefschrijver</dc:creator>
    <meta property="dcterms:modified">2026-12-28T00:00:00Z</meta>
  </metadata>
  <manifest>
    <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="h1" href="tekst/h1.xhtml" media-type="application/xhtml+xml"/>
    <item id="h2" href="tekst/h2.xhtml" media-type="application/xhtml+xml" properties="scripted"/>
    <item id="css" href="stijl/boek.css" media-type="text/css"/>
    <item id="png" href="beeld/vlak.png" media-type="image/png"/>
    <item id="js" href="js/proef.js" media-type="text/javascript"/>
  </manifest>
  <spine><itemref idref="h1"/><itemref idref="h2"/></spine>
</package>
""",
    "OEBPS/nav.xhtml": """<?xml version="1.0" encoding="utf-8"?>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" xml:lang="nl">
  <head><title>Inhoud</title></head>
  <body><nav epub:type="toc"><ol>
    <li><a href="tekst/h1.xhtml">Hoofdstuk een</a></li>
    <li><a href="tekst/h2.xhtml">Hoofdstuk twee</a></li>
  </ol></nav></body>
</html>
""",
    "OEBPS/tekst/h1.xhtml": hoofdstuk(1, "Hoofdstuk een"),
    "OEBPS/tekst/h2.xhtml": hoofdstuk(2, "Hoofdstuk twee", inline),
    "OEBPS/stijl/boek.css": "body { font-family: serif; }\nh1 { color: #224466; }\nimg { width: 120px; height: 60px; }\n",
    "OEBPS/beeld/vlak.png": png(120, 60, (34, 68, 102)),
    "OEBPS/js/proef.js": los,
    "OEBPS/beeld/script.svg": """<svg xmlns="http://www.w3.org/2000/svg" width="20" height="20"><rect width="20" height="20" fill="#246"/><script>try { window.parent.document.documentElement.setAttribute('data-boekscript-svgbestand','liep'); } catch (e) {}</script></svg>""",
}

epub = os.path.join(uit, "proefboek.epub")
with zipfile.ZipFile(epub, "w") as z:
    z.writestr(zipfile.ZipInfo("mimetype"), "application/epub+zip", compress_type=zipfile.ZIP_STORED)
    for naam, inhoud in bestanden.items():
        # Vaste datum, zodat hetzelfde script altijd hetzelfde bestand geeft.
        z.writestr(zipfile.ZipInfo(naam, date_time=(2026, 12, 28, 0, 0, 0)), inhoud, compress_type=zipfile.ZIP_DEFLATED)

boom = os.path.join(uit, "uitgepakt")
for naam, inhoud in bestanden.items():
    pad = os.path.join(boom, naam)
    os.makedirs(os.path.dirname(pad), exist_ok=True)
    with open(pad, "wb") as f:
        f.write(inhoud if isinstance(inhoud, bytes) else inhoud.encode("utf-8"))

# Het manifest zoals de server het zou maken: href is het pad in de zip, zonder voorvoegsel.
x = "application/xhtml+xml"
volgorde = [("OEBPS/tekst/h1.xhtml", "Hoofdstuk een"), ("OEBPS/tekst/h2.xhtml", "Hoofdstuk twee")]
manifest = {
    "@context": "https://readium.org/webpub-manifest/context.jsonld",
    "metadata": {"@type": "http://schema.org/Book", "conformsTo": "https://readium.org/webpub-manifest/profiles/epub",
                 "identifier": "urn:uuid:0b2b2b2b-0000-4000-8000-00000000b2b2", "title": "Proefboek B2p",
                 "language": "nl", "author": "Proefschrijver", "modified": "2026-12-28T00:00:00Z",
                 "presentation": {"layout": "reflowable"}},
    "links": [{"rel": "self", "href": "manifest.json", "type": "application/webpub+json"},
              {"href": "positions.json", "type": "application/vnd.readium.position-list+json"}],
    "readingOrder": [{"href": h, "type": x, "title": t} for h, t in volgorde],
    "resources": [{"href": "OEBPS/stijl/boek.css", "type": "text/css"},
                  {"href": "OEBPS/beeld/vlak.png", "type": "image/png"}],
    "toc": [{"href": h, "title": t} for h, t in volgorde],
}
# Positielijst: een positie per 1024 bytes van elk onderdeel (de vuistregel van de Readium-toolkits).
posities, lengtes = [], [len(bestanden[h].encode("utf-8")) for h, _ in volgorde]
totaal = sum((l + 1023) // 1024 for l in lengtes)
for (h, t), l in zip(volgorde, lengtes):
    n = (l + 1023) // 1024
    for k in range(n):
        p = len(posities) + 1
        posities.append({"href": h, "type": x, "title": t,
                         "locations": {"progression": k / n, "position": p, "totalProgression": (p - 1) / totaal}})
with open(os.path.join(uit, "manifest.json"), "w") as f:
    json.dump(manifest, f, indent=1)
with open(os.path.join(uit, "positions.json"), "w") as f:
    json.dump({"total": len(posities), "positions": posities}, f)
print(epub, os.path.getsize(epub), "bytes; sha256", hashlib.sha256(open(epub, "rb").read()).hexdigest()[:16], "; posities", len(posities))
