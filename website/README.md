# Pleya Website

Source for [pleya.app](https://pleya.app), built with SvelteKit and exported as a static site.

Pleya is a beautiful client for Plex and Jellyfin, currently in TestFlight beta for iOS, tvOS, and macOS. It is a fork based on the open-source [Plezy](https://github.com/edde746/plezy) project (GPL-3.0).

## Development

```bash
bun install
bun run dev
```

## Configuration

Outbound links and beta state live in `src/lib/config.ts`:

- `PUBLIC_TESTFLIGHT_URL`: public TestFlight invite link. When empty, the "Join the beta" CTA renders a disabled "coming soon" state.
- `SOURCE_REPO_URL`: upstream project for the GPL-3.0 attribution in the footer.

## Checks

```bash
bun run check
```

## Big P layers

The animated Big P on `/big-p` is an SVG rig (`src/lib/bigp`) built from image layers in
`src/lib/assets/bigp`. The source PNG layers are not in this repository. To regenerate the
WebP files from them (needs `cwebp`):

```bash
BIGP_SRC=/path/to/layers scripts/gen-bigp-layers.sh
```

## Build

```bash
bun run build
```

The production output is written to `build/` and is intentionally ignored by git.

## TV download and counter

`/install` is an unlisted page for the Android TV APK. The APK itself is mounted from
`/volume1/docker/pleya/downloads` on the NAS, outside the site image. The download
button first calls `/get/android-tv`, which records one download start and redirects
to the APK. `/download-counts.json` returns the total shown on the page. These are
download starts, not completed transfers or installations.

The counter database lives in `/volume1/docker/pleya/download-data` and survives
website redeploys. It stores daily totals only; no visitor identifiers. Deploy with
`./deploy-nas.sh`, which creates that data directory and starts both containers.

### Android version file

`/android-version.json` tells the Android app and the install page which build
`pleya-latest.apk` is: version name, version code, size, SHA-256 and the moment it was opened up. It
sits in the root of the downloads folder on the NAS and is only ever written by
`scripts/android_apk_publish.sh`.

One rule keeps the two in step: if the version file exists, it describes `pleya-latest.apk`. So the
script always removes the version file first, then swaps the APK, checks its SHA-256, and only then
writes a new version file. If it stops halfway there is no version file, and the app says nothing.
Running the same command again finishes the job. Never rename the APK or edit the version file by hand.

| Step | Where | Command | Effect |
| --- | --- | --- | --- |
| 1 | Mac | `scripts/android_apk_publish.sh voorbereiden <apk> <folder>` | makes `pleya-kandidaat-<build>.apk` and `.json` from the APK itself |
| 2 | Mac | upload both files to `/volume1/docker/pleya/inbox/` | nothing is reachable yet |
| 3 | NAS | `klaarzetten <build>` | checks the upload and puts it next to the current APK; no one is notified |
| 4 | NAS | `openzetten <build>` | after the test on real devices: swaps the APK and writes the version file |
| | NAS | `controleer` | compares the version file with the APK that is being served |
| | NAS | `terugzetten` | hands out the previous APK again, with its own version file if it had one |

The NAS steps run over ssh, with the script on stdin:
`ssh synology 'sh -s -- controleer' < scripts/android_apk_publish.sh`. It finds the folder by itself
and never prints it.

`openzetten` refuses a build number that is not higher than the one being served, because Android does
not install a lower number over a higher one. For the same reason `terugzetten` only helps people who
had not updated yet. The nginx rule for the version file reaches the NAS with `./deploy-nas.sh`; do
that before the first `openzetten`.
