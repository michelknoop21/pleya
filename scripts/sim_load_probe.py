"""Tijdelijke meting: wat belast de machine rond de start van de simulator."""
import json, os, subprocess, sys, time

out = open(sys.argv[1], "a")
launch_seen = {}
dumped = 0


def sh(cmd, t):
    t0 = time.time()
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=t)
        return r.stdout, time.time() - t0
    except Exception as e:
        return f"!{type(e).__name__}", time.time() - t0


while True:
    now = time.time()
    rec = {"t": now, "load": os.getloadavg()}
    rec["ps"], rec["ps_s"] = sh(["ps", "-Axo", "pid=,ppid=,state=,time=,rss=,command="], 30)
    rec["ps"] = "\n".join(l[:230] for l in rec["ps"].split("\n"))
    rec["vm"], _ = sh(["vm_stat"], 10)
    rec["swap"], _ = sh(["sysctl", "-n", "vm.swapusage", "kern.memorystatus_vm_pressure_level"], 10)
    out.write(json.dumps(rec) + "\n")
    out.flush()
    for l in rec["ps"].split("\n"):
        if "simctl launch" in l and "xcrun" not in l:
            pid = l.split()[0]
            launch_seen.setdefault(pid, now)
            age = now - launch_seen[pid]
            if (age > 30 and dumped == 0) or (age > 120 and dumped == 1):
                dumped += 1
                p = f"{sys.argv[1]}.spindump{dumped}.txt"
                subprocess.Popen(
                    ["sudo", "spindump", "-notarget", "3", "10", "-noBinary", "-file", p],
                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(max(0, 5 - (time.time() - now)))
