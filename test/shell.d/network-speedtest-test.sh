#!/bin/bash

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

# Measured against a local server whose speed is known: 20 Mbit/s for the
# whole test, however many connections share it.
tmp=$(mktemp -d)
trap 'kill "$server" 2>/dev/null || true; rm -rf "$tmp"' EXIT
cat >"$tmp/server.py" <<'PY'
import http.server, sys, threading, time
RATE = 20e6 / 8
lock, due = threading.Lock(), [0.0]
def pace(size):
    with lock:
        due[0] = max(due[0], time.monotonic()) + size / RATE
        wait = due[0] - time.monotonic()
    time.sleep(max(0, wait))
class Handler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *_): pass
    def do_GET(self):
        size = int(self.path.split("bytes=")[1])
        self.send_response(200); self.send_header("Content-Length", str(size)); self.end_headers()
        while size > 0:
            part = min(size, 16384); pace(part); self.wfile.write(b"x" * part); size -= part
    def do_POST(self):
        size = int(self.headers["Content-Length"])
        while size > 0:
            part = self.rfile.read(min(size, 16384)); pace(len(part)); size -= len(part)
        self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()
class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True
    def handle_error(self, *_): pass
server = Server(("127.0.0.1", 0), Handler)
print(server.server_port, flush=True)
server.serve_forever()
PY
python3 "$tmp/server.py" >"$tmp/port" &
server=$!
for ((i = 0; i < 100; i++)); do [[ -s $tmp/port ]] && break; sleep 0.05; done
export COLLIE_SPEEDTEST_URL="http://127.0.0.1:$(<"$tmp/port")"
command=$ROOT/bin/collie-network-speedtest

for direction in down up; do
  "$command" "$direction" >"$tmp/$direction"
  result=$(tail -n 1 "$tmp/$direction")
  awk -v mbps="$result" 'BEGIN { exit !(mbps > 17 && mbps < 23) }' ||
    fail "measures the $direction speed of a 20 Mbit/s link" "$(<"$tmp/$direction")"
  (( $(wc -l <"$tmp/$direction") > 10 )) || fail "reports the $direction speed while it measures" "$(<"$tmp/$direction")"
  pass "measures the $direction speed of a 20 Mbit/s link and reports it along the way"
done

for args in sideways "down extra"; do
  status=0
  # shellcheck disable=SC2086
  out=$("$command" $args 2>&1) || status=$?
  (( status == 2 )) && [[ $out == Usage:* ]] || fail "rejects '$args' without starting a test" "status $status: $out"
  pass "rejects '$args' without starting a test"
done

status=0
out=$(COLLIE_SPEEDTEST_URL=http://127.0.0.1:1 "$command" down 2>&1) || status=$?
(( status == 1 )) && [[ $out == "Speed test failed: "* ]] || fail "says why when the server cannot be reached" "status $status: $out"
pass "says why when the server cannot be reached"
