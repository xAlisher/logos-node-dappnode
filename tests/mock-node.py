#!/usr/bin/env python3
"""A stand-in for the node API, shaped like node 0.4.x around the switch to Online.

/cryptarchia/info answers Bootstrapping for the first BOOTSTRAP_POLLS calls, then
Online. Like the real node, the PoW service starts only once the chain is Online
and is not ready at that moment: start requests that arrive before READY_POLLS
further requests (of any kind) have reached it since it turned Online are dropped
(200, no effect).

  mock-node.py <port> <bootstrap_polls> <ready_polls> <state_file>
"""
import json, sys
from http.server import BaseHTTPRequestHandler, HTTPServer

port, boot, ready, state_file = int(sys.argv[1]), int(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
s = {"info_calls": 0, "online": False, "calls_since_online": 0, "is_mining": False, "armed": False, "start_calls": 0}

def save():
    with open(state_file, "w") as f:
        json.dump(s, f)

class H(BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, body):
        data = json.dumps(body, separators=(",", ":")).encode()  # compact, like the node
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def tick(self):
        if s["online"]:
            s["calls_since_online"] += 1

    def do_GET(self):
        self.tick()
        if self.path == "/cryptarchia/info":
            s["info_calls"] += 1
            s["online"] = s["online"] or s["info_calls"] > boot
            save()
            self.reply({"cryptarchia_info": {"state": "Online" if s["online"] else "Bootstrapping"}})
        elif self.path == "/pow/status":
            self.reply({"is_mining": s["is_mining"], "auto_claim": {"is_armed": s["armed"]}})
        else:
            self.send_error(404)

    def do_PUT(self):
        self.tick()
        ready_now = s["calls_since_online"] > ready
        if self.path == "/pow/mining/start":
            s["start_calls"] += 1
            s["is_mining"] = s["is_mining"] or ready_now
        elif self.path == "/pow/auto-claim/start":
            s["armed"] = s["armed"] or ready_now
        else:
            self.send_error(404)
            return
        save()
        self.reply({})

save()
HTTPServer(("127.0.0.1", port), H).serve_forever()
