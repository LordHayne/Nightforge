#!/usr/bin/env python3
"""GOG's and Epic's cloud saves, made up, on 127.0.0.1: what gogdl and legendary meet in tests/CloudSyncTest/probe.sh.

Both programs run unchanged. They speak HTTPS to their stores through `HTTPS_PROXY`, which is this server, and trust
its throwaway certificate through `REQUESTS_CA_BUNDLE`. A host it doesn't know gets a refusal, nothing is passed on.

The control side is plain HTTP on the same port:
  POST /control/put?store=gog&name=<dir>/<file>&at=<unix time>   a save from another computer (body: its content)
  POST /control/remove?store=gog&name=…                           another computer took it away
  POST /control/fail?method=PUT&after=1&how=500|cut               the store fails after so many requests
  POST /control/online?is=0|1                                     no network
  GET  /control/legendary?saves=<folder>                          legendary is about to run with this save folder
  GET  /control/state                                             everything in both clouds, as JSON
"""
import datetime
import gzip
import hashlib
import json
import socket
import ssl
import threading
import time
import urllib.parse
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

PLAYER = "player"  # no account: a word that stands where one would be
GOG_CLIENT = "c1"
EPIC_APP = "ProbeGame"


def iso(stamp):
    return datetime.datetime.fromtimestamp(stamp, tz=datetime.timezone.utc).isoformat()


class Clouds:
    def __init__(self):
        self.lock = threading.RLock()
        self.gog = {}   # "<dir>/<file>" → content (gzip), hash, last_modified, local
        self.epic = {}  # "ProbeGame/manifests/….manifest" → content, lastModified
        self.online = True
        self.fail = None
        self.lie = {"after": 0, "times": 0}  # so many of GOG's lists say 404 though there is something
        self.requests = []
        self.epic_attributes = {}
        self.before_legendary = lambda saves: None

    def wants_failure(self, method, path):
        """'500', 'cut' or None for this request to a save."""
        with self.lock:
            if not self.fail or self.fail["method"] != method:
                return None
            if self.fail["after"] > 0:
                self.fail["after"] -= 1
                return None
            if self.fail["times"] == 0:
                return None
            self.fail["times"] -= 1
            return self.fail["how"]

    def put_gog(self, name, packed, local, at=None):
        with self.lock:
            self.gog[name] = {"packed": packed, "hash": hashlib.md5(packed).hexdigest(),
                              "last_modified": iso(at if at is not None else time.time()), "local": local}


CLOUDS = Clouds()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *_):
        pass

    # The proxy's side: a tunnel that ends here.
    def do_CONNECT(self):
        if not CLOUDS.online:
            self.close_connection = True
            self.connection.close()
            return
        self.send_response(200, "Connection established")
        self.end_headers()
        self.wfile.flush()
        try:
            tunnel = self.server.tls.wrap_socket(self.connection, server_side=True)
        except (ssl.SSLError, OSError):
            self.close_connection = True
            return
        host = self.path.split(":")[0]
        try:
            Store(tunnel, self.client_address, self.server, host)
        except (ssl.SSLError, OSError):
            pass
        finally:
            try:
                tunnel.close()
            except OSError:
                pass
        self.close_connection = True

    # The control side.
    def do_GET(self):
        self.control(b"")

    def do_POST(self):
        self.control(self.rfile.read(int(self.headers.get("Content-Length") or 0)))

    def control(self, body):
        url = urllib.parse.urlsplit(self.path)
        query = dict(urllib.parse.parse_qsl(url.query))
        answer = {}
        with CLOUDS.lock:
            if url.path == "/control/put" and query["store"] == "gog":
                stamp = float(query.get("at", time.time()))
                CLOUDS.put_gog(query["name"], gzip.compress(body, 6, mtime=0), iso(float(query.get("local", stamp))), at=stamp)
            elif url.path == "/control/remove":
                CLOUDS.gog.pop(query["name"], None)
            elif url.path == "/control/removeepic":
                CLOUDS.epic.pop(query["name"], None)
            elif url.path == "/control/fail":
                CLOUDS.fail = {"method": query["method"], "after": int(query.get("after", 0)), "how": query.get("how", "500"),
                               "times": int(query.get("times", -1))} \
                    if query.get("method") else None
            elif url.path == "/control/lie":
                CLOUDS.lie = {"after": int(query["after"]), "times": int(query["times"])}
            elif url.path == "/control/online":
                CLOUDS.online = query["is"] == "1"
            elif url.path == "/control/clear":
                CLOUDS.gog.clear()
                CLOUDS.epic.clear()
                CLOUDS.requests.clear()
                CLOUDS.fail = None
                CLOUDS.lie = {"after": 0, "times": 0}
                CLOUDS.online = True
            elif url.path == "/control/epic":  # the game's attributes (CloudSaveFolder, CloudIncludeList …)
                CLOUDS.epic_attributes = json.loads(body)
            elif url.path == "/control/legendary":  # legendary is about to run with this save folder
                CLOUDS.before_legendary(query["saves"])
            elif url.path == "/control/state":
                answer = {
                    "gog": {name: {"text": gzip.decompress(save["packed"]).decode(errors="replace"), "last_modified": save["last_modified"],
                                   "local": save["local"], "hash": save["hash"]} for name, save in CLOUDS.gog.items()},
                    "epic": sorted(CLOUDS.epic),
                    "requests": CLOUDS.requests,
                }
        data = json.dumps(answer).encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)


class Store(BaseHTTPRequestHandler):
    """What lies behind the tunnel: GOG's and Epic's hosts."""
    protocol_version = "HTTP/1.1"

    def __init__(self, connection, address, server, host):
        self.host = host
        super().__init__(connection, address, server)

    def log_message(self, *_):
        pass

    def answer(self, status, data=b"", headers=()):
        if isinstance(data, (dict, list)):
            data = json.dumps(data).encode()
            headers = [("Content-Type", "application/json"), *headers]
        self.send_response(status)
        for key, value in headers:
            self.send_header(key, value)
        if status != 204:
            self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        if self.command != "HEAD" and status != 204:
            self.wfile.write(data)
        self.wfile.flush()

    def handle_request(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        url = urllib.parse.urlsplit(self.path)
        path = urllib.parse.unquote(url.path)
        with CLOUDS.lock:
            CLOUDS.requests.append(f"{self.command} {self.host}{path}")
        if not CLOUDS.online:
            self.close_connection = True
            self.connection.close()
            return
        if self.host == "cloudstorage.gog.com":
            return self.gog(path, body)
        if self.host == "content-system.gog.com" and path.endswith("/builds"):
            return self.answer(200, {"items": [{"link": "https://content-system.gog.com/meta/1"}]})
        if self.host == "content-system.gog.com":
            return self.answer(200, zlib.compress(json.dumps({"clientId": GOG_CLIENT, "clientSecret": "none"}).encode()))
        if self.host == "remote-config.gog.com":
            return self.answer(200, {"content": {"Windows": {"cloudStorage": {"enabled": True, "locations": [
                {"name": "saves", "location": "<?SAVED_GAMES?>/Probe"}]}}}})
        if self.host == "auth.gog.com":
            return self.answer(200, {"access_token": "none", "refresh_token": "none", "user_id": PLAYER, "expires_in": 3600})
        if self.host == "datastorage-public-service-liveegs.live.use1a.on.epicgames.com":
            return self.epic(path, body)
        if self.host.startswith("account-public-service") and path.endswith("/verify"):
            return self.answer(200, {"account_id": PLAYER, "displayName": PLAYER})
        if self.host.startswith("launcher-public-service") and "/assets/Windows" in path:
            return self.answer(200, [{"appName": EPIC_APP, "assetId": "a", "buildVersion": "1", "catalogItemId": "c",
                                      "labelName": "Live", "namespace": "n", "metadata": {}}])
        if self.host.startswith("launcher-public-service") and "/catalogItem/" in path:
            return self.answer(200, {"elements": [{}]})
        if self.host.startswith("entitlement-public-service"):
            return self.answer(200, [])
        if self.host.startswith("catalog-public-service"):
            return self.answer(200, {"c": {"id": "c", "title": "Probe Game", "namespace": "n", "customAttributes": CLOUDS.epic_attributes}})
        if self.host.startswith("launcher.store") and "graphql" in path:
            return self.answer(200, {"data": {"Achievement": {"productAchievementsRecordBySandbox": {
                "productId": "p", "sandboxId": "n", "totalAchievements": 0, "totalProductXP": 0, "achievementSets": [],
                "platinumRarity": {"percent": 0}, "achievements": []}}}})
        if self.host == "saves.probe":  # where the made-up Epic lets saves be read and written
            return self.epic_file(path.lstrip("/"), body)
        return self.answer(404, {"error": "not a host of this probe"})

    do_GET = do_PUT = do_POST = do_DELETE = do_HEAD = handle_request

    def broken(self):
        how = CLOUDS.wants_failure(self.command, self.path)
        if how == "cut":
            self.close_connection = True
            try:
                self.connection.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            return True
        if how == "hang":
            time.sleep(600)
            return True
        if how:
            self.answer(int(how), b"the probe says no")
            return True
        return False

    def gog(self, path, body):
        parts = path.strip("/").split("/", 3)  # v1, player, client, name
        if len(parts) == 3:
            with CLOUDS.lock:
                lies = CLOUDS.lie["after"] <= 0 and CLOUDS.lie["times"] > 0
                if CLOUDS.lie["after"] > 0:
                    CLOUDS.lie["after"] -= 1
                elif lies:
                    CLOUDS.lie["times"] -= 1
                listing = [{"bytes": len(s["packed"]), "last_modified": s["last_modified"], "hash": s["hash"], "name": n,
                            "content_type": "application/octet-stream"} for n, s in CLOUDS.gog.items()]
            return self.answer(200, listing) if listing and not lies else self.answer(404)
        name = parts[3]
        if self.broken():
            return None
        if self.command == "PUT":
            if self.headers.get("Etag") != hashlib.md5(body).hexdigest():
                return self.answer(422)
            CLOUDS.put_gog(name, body, self.headers.get("X-Object-Meta-LocalLastModified"))
            return self.answer(201)
        with CLOUDS.lock:
            save = CLOUDS.gog.get(name)
            if save is None:
                return self.answer(404)
            if self.command == "DELETE":
                del CLOUDS.gog[name]
                return self.answer(204)
        return self.answer(200, save["packed"], [("Content-Encoding", "gzip"), ("Etag", save["hash"]),
                                                 ("X-Object-Meta-LocalLastModified", save["local"])])

    def epic(self, path, body):
        # /api/v1/access/egstore/savesync/<player>/<app>/[manifests/]
        parts = path.strip("/").split("/")
        app = parts[6] if len(parts) > 6 else ""
        if self.command == "POST":
            names = json.loads(body)["files"]
            return self.answer(200, {"files": {n: {"writeLink": "https://saves.probe/" + urllib.parse.quote(f"{app}/{n}")} for n in names}})
        with CLOUDS.lock:
            files = {n: s for n, s in CLOUDS.epic.items() if n.startswith(app + "/" if app else "") and (len(parts) < 8 or "/manifests/" in n)}
            return self.answer(200, {"files": {f"savesync/{PLAYER}/{n}": {"readLink": "https://saves.probe/" + urllib.parse.quote(n),
                                                                           "lastModified": s["at"], "size": len(s["data"])}
                                               for n, s in files.items()}})

    def epic_file(self, name, body):
        if self.broken():
            return None
        if self.command == "PUT":
            with CLOUDS.lock:
                CLOUDS.epic[name] = {"data": body, "at": iso(time.time()).split("+")[0] + "Z"}
            return self.answer(200)
        save = CLOUDS.epic.get(name)
        return self.answer(200, save["data"]) if save else self.answer(404)


def serve(port, certificate, key):
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    server.daemon_threads = True
    server.tls = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    server.tls.load_cert_chain(certificate, key)
    return server
