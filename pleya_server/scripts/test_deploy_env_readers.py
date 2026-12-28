#!/usr/bin/env python3
"""Het echte deployscript met synthetische env en uitsluitend lokale SSH/buildstubs."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


SOURCE = Path(os.environ.get(
    "PLEYA_DEPLOY_SCRIPT", str(Path(__file__).resolve().parents[1] / "deploy-nas.sh")
))

SSH_STUB = r'''#!/usr/bin/env python3
import json, os, subprocess, sys
assert sys.argv[1] == 'synology', sys.argv
command = sys.argv[2]
with open(os.environ['DEPLOY_TEST_LOG'], 'a') as log:
    log.write(json.dumps({'ssh': command}) + '\n')
if command == 'test -e /dev/dri/renderD128':
    sys.exit(0 if os.environ['DEPLOY_TEST_RENDER'] == '1' else 1)
if 'docker compose' in command and 'up -d --build' in command:
    open(os.environ['DEPLOY_TEST_STARTED'], 'w').close()
    sys.exit(0)
if 'docker network inspect' in command:
    sys.exit(0)
command = command.replace(os.environ['DEPLOY_TEST_REMOTE'], os.environ['DEPLOY_TEST_LOCAL'])
sys.exit(subprocess.run(['/bin/sh', '-c', command]).returncode)
'''

CURL_STUB = r'''#!/usr/bin/env python3
import json, os, sys
with open(os.environ['DEPLOY_TEST_LOG'], 'a') as log:
    log.write(json.dumps({'curl': sys.argv[-1]}) + '\n')
sys.exit(0 if sys.argv[-1] == os.environ['DEPLOY_TEST_URL'] else 1)
'''

DOCKER_STUB = r'''#!/bin/sh
case "$*" in
  "compose "*" logs --no-color pleya-server") cat "$DEPLOY_TEST_SERVER_LOG" ;;
  *) exit 91 ;;
esac
'''

SOFTWARE = '{"level":"INFO","msg":"omzetten in software","component":"startup","reason":"testcodering mislukte: \\"va\\" weigert"}'
HARDWARE = '{"level":"INFO","msg":"omzetten met hardwareversnelling","component":"startup","accel":"vaapi","node":"/dev/dri/renderD128"}'
FAILED = '{"level":"WARN","msg":"omzetten met hardware mislukte, nieuwe poging in software","error":"x"}'
OFF = '{"level":"WARN","msg":"omzetten staat uit: ffmpeg is niet bereikbaar","component":"startup","path":"ffmpeg"}'
CONFIRMED = "de server zet om met hardwareversnelling (proefcodering geslaagd)"
# naam: (render-device op de NAS, serverlog, verwachte regel)
TRANSCODE_CASES = {
    "hw_confirmed": (True, [SOFTWARE, HARDWARE, FAILED], CONFIRMED),
    "hw_device_but_software": (True, [HARDWARE, SOFTWARE], '! de server zet om in SOFTWARE, terwijl de NAS een render-device heeft: testcodering mislukte: \\"va\\" weigert'),
    "hw_no_device": (False, [SOFTWARE], "  de server zet om in software: testcodering mislukte"),
    "hw_transcoding_off": (True, [OFF], "! omzetten staat uit"),
    "hw_silent_log": (True, ['{"msg":"iets anders"}'], "! onbekend of de server hardwareversnelling gebruikt"),
}

TAR_STUB = r'''#!/usr/bin/env python3
import os, subprocess, sys
if sys.argv[1] == 'xzf' and os.environ.get('DEPLOY_TEST_FAIL_EXTRACT') == '1':
    subprocess.run([os.environ['DEPLOY_TEST_TAR'], *sys.argv[1:]], check=True)
    sys.exit(73)
if sys.argv[1] == 'czf' and os.environ.get('DEPLOY_TEST_CORRUPT_UPLOAD') == '1':
    sys.stdout.write('broken archive')
    sys.exit(0)
sys.exit(subprocess.run([os.environ['DEPLOY_TEST_TAR'], *sys.argv[1:]]).returncode)
'''


class DeployEnvReadersTest(unittest.TestCase):
    def test_actual_deploy_readers(self):
        cases = [
            ("defaults", "prod", None, [], [], True),
            ("single_equals_in_path", "prod", None, ["./backup=active"], ["8832"], True),
            ("different_backup", "prod", None, ["./missing", "./backup=active"], ["8832"], True),
            ("identical_backup", "prod", None, ["./data/backups", "./data/backups"], ["8832"], True),
            ("different_port", "prod", None, ["./data/backups"], ["9999", "8832"], True),
            ("identical_port", "prod", None, ["./data/backups"], ["8832", "8832"], True),
            ("private_test_both", "test", "/volume1/pleya-private", ["./missing", "./backup=active"], ["9999", "8833"], True),
            ("test_rejects_production_port", "test", "/volume1/pleya-private", ["./data/backups"], ["8832", "8833"], False),
            ("failed_extract", "prod", None, [], [], False),
            ("corrupt_upload", "prod", None, [], [], False),
            ("missing_index", "prod", None, [], [], False),
            ("fresh_deploy", "prod", None, [], [], True),
            ("failed_extract_fresh", "prod", None, [], [], False),
        ] + [(name, "prod", None, [], [], True) for name in TRANSCODE_CASES]
        for name, instance, root, backups, ports, accepted in cases:
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temporary:
                work = Path(temporary)
                server = work / "server"
                server.mkdir()
                shutil.copyfile(SOURCE, server / "deploy-nas.sh")
                for filename in ("Dockerfile", "compose.yaml", "compose.test.yaml", "compose.hwaccel.yaml",
                                 ".dockerignore", "go.mod", "go.sum", "cmd/main.go",
                                 "internal/web/dist/index.html", "internal/web/dist/new.js"):
                    target = server / filename
                    target.parent.mkdir(parents=True, exist_ok=True)
                    target.write_text("new bundle")
                if name == "missing_index":
                    (server / "internal/web/dist/index.html").unlink()
                web = work / "pleya_web/scripts"
                web.mkdir(parents=True)
                build = web / "build-into-server.sh"
                build.write_text('#!/bin/sh\ntouch "$DEPLOY_TEST_BUILD"\n')
                build.chmod(0o755)
                remote = work / "synthetic-nas"
                (remote / "data/backups").mkdir(parents=True)
                (remote / "backup=active").mkdir()
                leaf = "pleya-server-test" if instance == "test" else "pleya-server"
                values = ["POSTGRES_PASSWORD=synthetic-only-not-a-credential"]
                if instance == "test":
                    values += ["PLEYA_SERVER_CONTAINER=pleya-server-test",
                               "PLEYA_SERVER_DB_CONTAINER=pleya-server-test-db",
                               "PLEYA_SERVER_NETWORK=pleya-server-test_default"]
                values += ["PLEYA_SERVER_BACKUP_HOST=" + value for value in backups]
                values += ["PLEYA_SERVER_HOST_PORT=" + value for value in ports]
                (remote / ".env").write_text("\n".join(values) + "\n")
                original_env = (remote / ".env").read_bytes()
                dist = remote / "internal/web/dist"
                dist.mkdir(parents=True)
                (dist / "index.html").write_text("previous bundle")
                (dist / "stale.js").write_text("old chunk")
                if name in ("fresh_deploy", "failed_extract_fresh"):
                    shutil.rmtree(dist)
                original_dist = {path.name: path.read_text() for path in dist.glob("*")}
                binary = work / "bin"
                binary.mkdir()
                for tool, source in {"ssh": SSH_STUB, "curl": CURL_STUB,
                                     "tar": TAR_STUB,
                                     "sleep": "#!/bin/sh\nexit 0\n",
                                     "docker": DOCKER_STUB}.items():
                    target = binary / tool
                    target.write_text(source)
                    target.chmod(0o755)
                log = work / "calls.jsonl"
                render, server_log, transcode_line = TRANSCODE_CASES.get(name, (False, [], None))
                (work / "server.log").write_text("".join("pleya-server  | " + line + "\n" for line in server_log))
                env = dict(os.environ)
                env.pop("PLEYA_DEPLOY_ROOT", None)
                if root is not None:
                    env["PLEYA_DEPLOY_ROOT"] = root
                env.update(PATH=str(binary) + os.pathsep + env["PATH"],
                           PLEYA_INSTANCE=instance,
                           DEPLOY_TEST_RENDER="1" if render else "0",
                           DEPLOY_TEST_SERVER_LOG=str(work / "server.log"),
                           DEPLOY_TEST_REMOTE=(root or "/volume1/docker") + "/" + leaf,
                           DEPLOY_TEST_LOCAL=str(remote),
                           DEPLOY_TEST_LOG=str(log), DEPLOY_TEST_BUILD=str(work / "built"),
                           DEPLOY_TEST_TAR=shutil.which("tar"), DEPLOY_TEST_STARTED=str(work / "started"),
                           DEPLOY_TEST_FAIL_EXTRACT="1" if name.startswith("failed_extract") else "0",
                           DEPLOY_TEST_CORRUPT_UPLOAD="1" if name == "corrupt_upload" else "0",
                           DEPLOY_TEST_URL="http://127.0.0.1:" + ("8833" if instance == "test" else "8832") + "/readyz")
                result = subprocess.run(["sh", str(server / "deploy-nas.sh")], env=env,
                                        capture_output=True, text=True, timeout=20)
                self.assertEqual(result.returncode, 0 if accepted else 1, result.stdout + result.stderr)
                if transcode_line:
                    self.assertIn(transcode_line, result.stdout + result.stderr)
                    if transcode_line != CONFIRMED:
                        self.assertNotIn("hardwareversnelling aan", result.stdout)
                        self.assertNotIn(CONFIRMED, result.stdout)
                self.assertEqual((work / "built").exists(), accepted or name in
                                 ("failed_extract", "corrupt_upload", "missing_index", "failed_extract_fresh"))
                self.assertEqual((work / "started").exists(), accepted)
                self.assertEqual((remote / ".env").read_bytes(), original_env)
                self.assertEqual({path.name: path.read_text() for path in dist.glob("*")},
                                 {"index.html": "new bundle", "new.js": "new bundle"} if accepted else original_dist)
                self.assertEqual(list(remote.glob(".deploy-sources.*")), [])
                calls = [json.loads(line) for line in log.read_text().splitlines()]
                urls = [call["curl"] for call in calls if "curl" in call]
                self.assertEqual(urls, [env["DEPLOY_TEST_URL"]] if accepted else [])


if __name__ == "__main__":
    unittest.main(verbosity=2)
