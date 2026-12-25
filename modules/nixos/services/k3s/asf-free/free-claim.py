#!/usr/bin/env python3
# free-claim.py: addlicense every 100%-off game via ASF's IPC (from asf-free.service,
# through a port-forward like asf-login.sh). Sent app IDs: $STATE_DIRECTORY/claimed.txt.
import json
import os
import re
import socket
import subprocess
import sys
import time
import urllib.parse
import urllib.request

SEARCH = ("https://store.steampowered.com/search/results/"
          "?query=&start=0&count=100&specials=1&maxprice=free&cc=us&infinite=1&json=1")
IPC = "http://127.0.0.1:1242/Api/Command"
PORT = 1242

state_dir = os.environ.get("STATE_DIRECTORY", "/var/lib/asf-free")
state_file = os.path.join(state_dir, "claimed.txt")


def free_app_ids():
    with urllib.request.urlopen(SEARCH, timeout=30) as resp:
        html = json.loads(resp.read()).get("results_html", "")
    ids = []
    for row in html.split('<a href="')[1:]:
        app = re.search(r'data-ds-appid="(\d+)"', row)
        disc = re.search(r'data-discount="(\d+)"', row)
        if app and disc and disc.group(1) == "100":
            ids.append(app.group(1))
    return ids


def claimed():
    if not os.path.exists(state_file):
        return set()
    with open(state_file) as f:
        return {line.strip() for line in f if line.strip()}


def remember(app_id):
    with open(state_file, "a") as f:
        f.write(app_id + "\n")


def wait_for_port(timeout=30):
    end = time.time() + timeout
    while time.time() < end:
        try:
            socket.create_connection(("127.0.0.1", PORT), timeout=1).close()
            return True
        except OSError:
            time.sleep(0.5)
    return False


def send(app_id):
    body = json.dumps({"Command": f"addlicense ASF app/{app_id}"}).encode()
    req = urllib.request.Request(IPC, data=body, method="POST",
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=120) as resp:
        return resp.status, resp.read().decode(errors="replace")


def main():
    try:
        ids = free_app_ids()
    except OSError as err:
        sys.exit(f"store search failed: {err}")

    todo = [i for i in ids if i not in claimed()]
    print(f"{len(ids)} free, {len(todo)} new")
    if not todo:
        return

    forward = subprocess.Popen(
        ["k3s", "kubectl", "-n", "asf", "port-forward", "deploy/asf", f"{PORT}:{PORT}"])
    try:
        if not wait_for_port():
            sys.exit("asf port-forward did not come up")
        for app_id in todo:
            try:
                status, body = send(app_id)
                print(f"app/{app_id}: {status} {body[:200]}")
                if status == 200:
                    remember(app_id)
            except OSError as err:
                print(f"app/{app_id}: {err}", file=sys.stderr)
    finally:
        forward.terminate()
        forward.wait()


if __name__ == "__main__":
    main()
