#!/usr/bin/env python3
"""Richt een lege Jellyfin of Emby in voor scripts/media_server_proof.sh.

Doorloopt de eerste start, maakt de bibliotheken en wacht tot alle verzonnen
titels gescand zijn. De metadata-diensten staan uit: niets wordt opgezocht.
"""

import json
import sys
import time
import urllib.parse
import urllib.request

EMBY = sys.argv[1] == "emby"
BASE = sys.argv[2]
USER = "proef"
OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))
token = ""


def call(method, path, body=None, **query):
    value = 'MediaBrowser Client="proef", Device="proef", DeviceId="proef", Version="1"'
    if token and not EMBY:
        value += f', Token="{token}"'
    headers = {"X-Emby-Authorization" if EMBY else "Authorization": value, "Content-Type": "application/json"}
    if token and EMBY:
        headers["X-Emby-Token"] = token
    url = BASE + path + ("?" + urllib.parse.urlencode(query) if query else "")
    data = None if body is None else json.dumps(body).encode()
    with OPENER.open(urllib.request.Request(url, method=method, headers=headers, data=data), timeout=30) as response:
        raw = response.read()
    return json.loads(raw) if raw else None


def wait(what, ready, seconds=180):
    end = time.monotonic() + seconds
    last = None
    while time.monotonic() < end:
        try:
            last = ready()
            if last is True:
                return
        except OSError as error:
            last = error
        time.sleep(2)
    sys.exit(f"{what} niet klaar na {seconds} s (laatste stand: {last})")


def started():
    call("GET", "/Startup/Configuration")
    return True


wait("server", started)
time.sleep(4)
print(sys.argv[1], call("GET", "/System/Info/Public")["Version"])
call(
    "POST",
    "/Startup/Configuration",
    {"UICulture": "en-US", "MetadataCountryCode": "NL", "PreferredMetadataLanguage": "en"},
)
call("GET", "/Startup/User")
call("POST", "/Startup/User", {"Name": USER, "Password": USER})
call("POST", "/Startup/Complete")
session = call("POST", "/Users/AuthenticateByName", {"Username": USER, "Pw": USER})
token = session["AccessToken"]
user_id = session["User"]["Id"]

# De tv-bibliotheek moet vooraan staan: alleen dan geeft Jellyfin 10.11 met GroupItems een serie terug (PR #850).
# Jellyfin sorteert zonder lidwoord, dus "A Series" zou achter "Films" komen.
for name, kind, folder in (("Docu", "tvshows", "series"), ("Films", "movies", "films")):
    options = {
        "PathInfos": [{"Path": f"/media/{folder}"}],
        "TypeOptions": [
            {"Type": t, "MetadataFetchers": [], "ImageFetchers": []} for t in ("Series", "Season", "Episode", "Movie")
        ],
    }
    if EMBY:
        call(
            "POST",
            "/Library/VirtualFolders",
            {
                "Name": name,
                "CollectionType": kind,
                "RefreshLibrary": False,
                "Paths": [f"/media/{folder}"],
                "LibraryOptions": options,
            },
        )
    else:
        call(
            "POST",
            "/Library/VirtualFolders",
            {"LibraryOptions": options},
            name=name,
            collectionType=kind,
            refreshLibrary="false",
        )
call("POST", "/Library/Refresh", {} if EMBY else None)


def scanned():
    found = tuple(
        len(call("GET", f"/Users/{user_id}/Items", Recursive="true", IncludeItemTypes=t, Fields="MediaStreams")["Items"])
        for t in ("Movie", "Series", "Episode")
    )
    probed = [
        i
        for i in call("GET", f"/Users/{user_id}/Items", Recursive="true", IncludeItemTypes="Movie,Episode")["Items"]
        if i.get("RunTimeTicks")
    ]
    return True if found == (3, 3, 6) and len(probed) == 9 else f"films, series, afleveringen {found}, gemeten {len(probed)}"


wait("scan", scanned)
print("films 3, series 3, afleveringen 6")
