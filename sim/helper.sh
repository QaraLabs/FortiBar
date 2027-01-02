#!/bin/sh
# Stands in for the root helper: says what openfortivpn and pppd would, and touches no network.
# The gateway's name picks what happens. ppp77 doesn't exist, so nothing real is pinged or routed.
case "$1" in
version) echo 'fortibar-helper 1' ;;
route) echo "$*" >> "$HOME/routes" ;;
connect)
    conf=$(cat)
    printf '%s\n' "$conf" >> "$HOME/configs"
    echo "pid $$ args $*" >> "$HOME/runs"
    host=$(printf '%s\n' "$conf" | sed -n 's/^host = //p')
    trap 'echo "INFO:   Cancelling threads..."; kill "$nap" 2>/dev/null; echo "INFO:   Logged out."; exit 0' TERM
    case "$host" in
    deny.test) echo 'ERROR:  Could not authenticate to gateway. Please check the password, client certificate, etc.'; exit 1 ;;
    pin.test)
        case "$conf" in *trusted-cert*) ;; *)
            echo 'ERROR:  Gateway certificate validation failed, and the certificate digest is not in the local whitelist. If you trust it, rerun with:'
            echo 'ERROR:      --trusted-cert 2d5a1b9e0f3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d5e6f708192a3b4c5d6'
            exit 1 ;;
        esac ;;
    esac
    echo 'INFO:   Connected to gateway.'
    echo 'INFO:   Authenticated.'
    printf 'Using interf' ; sleep 0.05; echo 'ace ppp77'
    echo 'INFO:   Got addresses: [10.9.8.7], ns [0.0.0.0, 0.0.0.0]'
    echo 'INFO:   Tunnel is up and running.'
    if [ "$host" = drop.test ] && [ ! -e "$HOME/dropped" ]; then : > "$HOME/dropped"; sleep 1.2; echo 'ERROR:  read: Connection reset by peer'; exit 1; fi
    sleep 1000 & nap=$!
    wait "$nap"
    ;;
*) exit 2 ;;
esac
