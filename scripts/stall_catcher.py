"""Tijdelijk: legt een spindump vast terwijl de app niet antwoordt."""
import http.client, json, subprocess, sys, time, os
out = sys.argv[1]
os.makedirs(out, exist_ok=True)
last_ok = None
dumped = set()
log = open(f"{out}/catcher.jsonl", "a", buffering=1)
def pid():
    r = subprocess.run(["pgrep", "-f", "CoreSimulator/Devices/.*/Runner.app/Runner"], capture_output=True, text=True)
    p = r.stdout.split()
    return p[0] if p else None
while True:
    t = time.time()
    try:
        c = http.client.HTTPConnection("127.0.0.1", 47317, timeout=3)
        c.request("GET", "/v1/health", headers={"X-Pleya-Verify": "PleyaVerify/1"})
        c.getresponse().read()
        last_ok = t
    except ConnectionRefusedError:
        last_ok = None
    except Exception as e:
        p = pid()
        log.write(json.dumps({"at": t, "pid": p, "stil": last_ok and round(time.time() - last_ok, 1), "e": str(e), "load": os.getloadavg()[0]}) + "\n")
        if p and last_ok and p not in dumped and len(dumped) < 6:
            dumped.add(p)
            f = f"{out}/spindump-{p}.txt"
            a = time.time()
            subprocess.run(["sudo", "spindump", p, "4", "10", "-o", f], capture_output=True)
            subprocess.run(["sudo", "chmod", "644", f]); subprocess.run(["gzip", f])
            log.write(json.dumps({"dump": p, "van": a, "tot": time.time()}) + "\n")
    time.sleep(1)
