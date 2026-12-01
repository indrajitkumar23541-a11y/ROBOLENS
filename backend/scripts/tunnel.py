import subprocess
import time
import sys

print("[ROBOLENS TUNNEL] Starting persistent tunnel on port 8000...")
while True:
    try:
        # Launch localtunnel with fixed subdomain robolens-live
        p = subprocess.Popen(["npx", "-y", "localtunnel", "--port", "8000", "--subdomain", "robolens-live"], shell=True)
        p.wait()
    except Exception as e:
        print("[ROBOLENS TUNNEL] Restarting tunnel after error:", e)
    time.sleep(2)
