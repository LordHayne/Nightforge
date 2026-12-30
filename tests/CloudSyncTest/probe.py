#!/usr/bin/env python3
"""gogdl and legendary themselves in the cases of tests/CloudSyncTest: see probe.sh, which builds the test program and calls
  probe.py <python with their packages> <gogdl's source> <folder to work in> <test program>

Starts stores.py's server on 127.0.0.1 with a throwaway certificate and writes two small programs that call the real ones:
with a home of their own, no account (made-up tokens the server takes), through that server, and in a sandbox that lets them
speak to this Mac alone. Nothing of the player's is read, no store is asked."""
import json
import os
import pathlib
import shutil
import subprocess
import sys
import threading
import time

import stores

SANDBOX = '(version 1)(allow default)(deny network-outbound (remote ip "*:*"))(allow network-outbound (remote ip "localhost:*"))'
APP = stores.EPIC_APP


def write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(value if isinstance(value, str) else json.dumps(value))


def legendary_config(folder, saves):
    """What legendary knows of a player who is signed in and has one game."""
    asset = {"app_name": APP, "asset_id": "a", "build_version": "1", "catalog_item_id": "c", "label_name": "Live", "namespace": "n", "metadata": {}}
    write(folder / "user.json", {"access_token": "none", "refresh_token": "none", "account_id": stores.PLAYER, "displayName": stores.PLAYER,
                                 "expires_at": "2099-01-01T00:00:00.000Z", "refresh_expires_at": "2099-01-01T00:00:00.000Z"})
    write(folder / "installed.json", {APP: {"app_name": APP, "install_path": str(folder / "game"), "title": "Probe Game", "version": "1",
                                            "platform": "Windows", "is_dlc": False, "save_path": saves}})
    write(folder / f"metadata/{APP}.json", {"app_name": APP, "app_title": "Probe Game", "asset_infos": {"Windows": asset}, "metadata": {
        "id": "c", "title": "Probe Game", "namespace": "n", "customAttributes": stores.CLOUDS.epic_attributes}})


def main():
    python, gogdl, work, program = sys.argv[1], pathlib.Path(sys.argv[2]).resolve(), pathlib.Path(sys.argv[3]).resolve(), sys.argv[4]
    shutil.rmtree(work / "world", ignore_errors=True)
    world = work / "world"
    (world / "home/tmp").mkdir(parents=True)
    certificate, key = world / "certificate.pem", world / "key.pem"
    subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=probe", "-keyout", key, "-out", certificate, "-addext",
                    "subjectAltName=DNS:*.gog.com,DNS:gog.com,DNS:*.epicgames.com,DNS:*.store.epicgames.com,DNS:*.ol.epicgames.com,DNS:*.live.use1a.on.epicgames.com,DNS:saves.probe"],
                   check=True, capture_output=True)
    server = stores.serve(0, str(certificate), str(key))
    port = server.server_address[1]
    threading.Thread(target=server.serve_forever, daemon=True).start()
    # gogdl's own C module for deltas isn't needed for saves, and not built here.
    write(world / "shim/gogdl_xdelta3.py", "")
    # Before each call legendary's folder is written anew: the game's lists change with the case, the save folder with the computer.
    stores.CLOUDS.before_legendary = lambda saves: legendary_config(world / "legendary", saves)
    proxy = f"http://127.0.0.1:{port}"
    common = "\n".join(f"export {name}='{value}'" for name, value in {
        "HOME": world / "home", "PATH": "/usr/bin:/bin", "HTTPS_PROXY": proxy, "https_proxy": proxy, "REQUESTS_CA_BUNDLE": certificate,
        "NO_COLOR": "1", "PYTHONDONTWRITEBYTECODE": "1", "GOGDL_CONFIG_PATH": world / "gogdl", "LEGENDARY_CONFIG_PATH": world / "legendary",
        "WINEPREFIX": world / "prefix"}.items())
    write(world / "gogdl/auth.json", {"46899977096215655": {"access_token": "none", "refresh_token": "none", "user_id": stores.PLAYER,
                                                            "loginTime": time.time(), "expires_in": 360000}})
    sandbox = f"exec /usr/bin/sandbox-exec -p '{SANDBOX}' '{python}'"
    write(world / "gogdl.sh", f"#!/bin/sh\n{common}\nexport PYTHONPATH='{gogdl}:{world / 'shim'}'\n"
                              f"{sandbox} -m gogdl.cli --auth-config-path '{world / 'gogdl/auth.json'}' \"$@\"\n")
    write(world / "legendary.sh", f"#!/bin/sh\n/usr/bin/curl -s -G --data-urlencode \"saves=$PROBE_SAVES\" '{proxy}/control/legendary' > /dev/null\n{common}\n"
                                  f"{sandbox} -m legendary.cli \"$@\"\n")
    for name in ["gogdl.sh", "legendary.sh"]:
        (world / name).chmod(0o755)
    home = str(world / "home")
    environment = {**os.environ, "HOME": home, "CFFIXED_USER_HOME": home, "TMPDIR": home + "/tmp/", "PROBE_GOGDL": str(world / "gogdl.sh"),
                   "PROBE_LEGENDARY": str(world / "legendary.sh"), "PROBE_PORT": str(port)}
    sys.exit(subprocess.run([program], env=environment).returncode)


if __name__ == "__main__":
    main()
