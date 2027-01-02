#!/bin/bash
# Runs the whole app against sim/helper.sh: the menu bar item, the engine, the socket and the command
# line, with a home folder of its own. Takes about 20 seconds. On a Mac it needs a desktop session.
set -u
cd "$(dirname "$0")/.." || exit 1
# Short, because a Unix socket's path has room for 103 bytes.
H=$(mktemp -d /tmp/fortibar.XXXXXX) || exit 1
APP=$H/FortiBar
blood build fortibar.sim.main -o "$APP" > "$H/build" 2>&1 || { cat "$H/build"; exit 1; }
if [ "$(uname)" = Darwin ]; then
    DIR="$H/Library/Application Support/FortiBar"; mode() { stat -f %Lp "$1"; }
else
    DIR="$H/.config/fortibar"; mode() { stat -c %a "$1"; }; unset XDG_CONFIG_HOME XDG_STATE_HOME
fi
mkdir -p "$DIR"
cat > "$DIR/config.json" <<'J'
{"servers": [
  {"id": "a", "name": "Office", "host": "up.test", "username": "me"},
  {"id": "b", "name": "Branch", "host": "up.test", "username": "me", "no_routes_dns": true, "static_routes": ["10.20.0.0/16"]},
  {"id": "drop", "name": "Flaky", "host": "drop.test", "username": "me", "auto_reconnect": true},
  {"id": "deny", "name": "Denied", "host": "deny.test", "username": "me"},
  {"id": "pin", "name": "Pinned", "host": "pin.test", "username": "me"}
], "openfortivpn_path": "/usr/bin/true"}
J
fb() { env HOME="$H" FORTIBAR_HELPER="$PWD/sim/helper.sh" "$APP" "$@"; }
failed=0
# check NAME EXPECTED-EXIT EXPECTED-TEXT command…
check() {
    local name=$1 code=$2 text=$3; shift 3
    local out; out=$("$@" 2>&1); local got=$?
    if [ "$got" = "$code" ] && [[ "$out" == *"$text"* ]]; then echo "ok    $name"; else echo "FAIL  $name: exit $got: $out"; failed=1; fi
}

check "status without the app" 3 "not running" fb status
check "a typo is refused" 2 "unknown option --auto-conect" fb edit Office --auto-conect
check "add needs a host" 2 "add needs --host and --user" fb add X
check "a route must be a network" 2 "Invalid route" fb edit Office --route 10.0.0.0/33

env HOME="$H" FORTIBAR_HELPER="$PWD/sim/helper.sh" "$APP" > "$H/out" 2>&1 & app=$!
for _ in $(seq 50); do [ -e "$DIR/state.json" ] && break; sleep 0.1; done
check "the app starts" 0 "No active tunnels" fb status
check "the folder and the socket are private" 0 "700 600" echo "$(mode "$DIR") $(mode "$DIR/cli.sock")"
check "a second app gives way" 1 "already running" env HOME="$H" FORTIBAR_HELPER="$PWD/sim/helper.sh" "$APP"

check "connect waits for the tunnel" 0 "Connected Office (10.9.8.7, ppp77)" fb connect off
fb disconnect Office --no-wait; sleep 0.5
check "disconnect takes no time" 0 "No active tunnels" fb status
fb connect Office > /dev/null
check "status shows it" 0 "ppp77" fb status
check "the password reached the helper" 0 "password = secret" cat "$H/configs"
check "switching drops the other" 0 "Connected Branch" fb connect Branch
check "only one is up" 0 "Branch" fb status
check "routes and DNS were left alone" 0 "--no-routes --no-dns" cat "$H/runs"
sleep 0.3
check "the static route was added" 0 "route add 10.20.0.0/16 ppp77" cat "$H/routes"
check "disconnect" 0 "Disconnected" fb disconnect --all
sleep 0.3
check "and taken away" 0 "route delete 10.20.0.0/16 ppp77" cat "$H/routes"

check "a wrong password fails" 1 "Authentication failed" fb connect Denied
check "the first certificate is trusted" 0 "Connected Pinned" fb connect Pinned
check "and pinned" 0 "2d5a1b9e0f3c4d5e" fb show Pinned
check "settings reach the app" 0 "on" fb settings --allow-multiple on
check "several at once" 0 "Connected Office" fb connect Office
check "two are up" 0 "2" sh -c "HOME='$H' '$APP' status | grep -c connected"

check "a flaky gateway connects" 0 "Connected Flaky" fb connect Flaky
sleep 4.5
check "and reconnects after a drop" 0 "connected" sh -c "HOME='$H' '$APP' status | grep Flaky"
check "the log says so" 0 "Reconnecting in 2s (attempt 1)" fb logs -n 200

check "add a server" 0 "Added New One" fb add "New One" --host new.test --user me
check "the app knows it" 1 "No saved password" fb connect new
check "remove it" 0 "Removed New One" fb remove "New One" --yes
check "garbage on the socket is refused" 0 "invalid request" sh -c "echo nonsense | nc -U -w 2 '$DIR/cli.sock'"

tunnels=$(sed -n 's/^pid \([0-9]*\) .*/\1/p' "$H/runs")
kill "$app"; wait "$app"; code=$?
check "it ends well on SIGTERM" 0 "0" echo "$code"
left=0; for p in $tunnels; do kill -0 "$p" 2>/dev/null && left=$((left + 1)); done
check "no tunnel outlives it" 0 "0" echo "$left"
check "no state or socket is left" 0 "gone" sh -c "[ ! -e '$DIR/state.json' ] && [ ! -e '$DIR/cli.sock' ] && echo gone"
check "every connection was recorded" 0 '"endedBy":"quit"' cat "$DIR/stats.json"

env HOME="$H" FORTIBAR_HELPER="$PWD/sim/helper.sh" "$APP" > "$H/out" 2>&1 & app=$!
for _ in $(seq 50); do [ -e "$DIR/state.json" ] && break; sleep 0.1; done
kill "$app"; wait "$app"
check "it ends as well without a tunnel" 3 "not running" fb status
check "and leaves nothing either" 0 "gone" sh -c "[ ! -e '$DIR/state.json' ] && [ ! -e '$DIR/cli.sock' ] && echo gone"
[ $failed = 0 ] && rm -rf "$H" || echo "kept $H"
exit $failed
