<p align="center"><img src="docs/assets/icon.png" width="128" height="128" alt="FortiBar app icon: a curved white F and dot on graphite"></p>

<h1 align="center">FortiBar</h1>
<p align="center">
  <img alt="macOS 15+ · Linux · Windows" src="https://img.shields.io/badge/macOS%2015%2B%20%C2%B7%20Linux%20%C2%B7%20Windows-blue">
  <img alt="Blood 0.0.30" src="https://img.shields.io/badge/Blood-0.0.30-red">
  <img alt="License: GPL v3" src="https://img.shields.io/badge/license-GPLv3-green">
</p>

> **FortiBar** is a fast, cross-platform menu bar / system tray FortiVPN client for several simultaneous tunnels (via [openfortivpn](https://github.com/adrienverge/openfortivpn) on macOS/Linux and [OpenConnect](https://www.infradead.org/openconnect/) on Windows), written in [Blood](https://github.com/anomalyco/blood), with auto-reconnect, tunnel health checks, statistics and a CLI.
>
> Inspired by [OpenFortiMac](https://github.com/rempairamore/OpenFortiMac) by [@rempairamore](https://github.com/rempairamore) and released under GPL-3.0. Not affiliated with Fortinet. Website: [qaralabs.github.io/FortiBar](https://qaralabs.github.io/FortiBar/).

## Platforms

| | macOS 15+, Apple silicon | Linux, x86-64 and arm64 | Windows 10/11, x86-64 |
|---|---|---|---|
| **Tunnel** | `openfortivpn` | `openfortivpn` | `openconnect --protocol=fortinet` |
| **Root / Admin** | Privileged helper via `sudo` | Privileged helper via `sudo` / `pkexec` | Run as Administrator |
| **Passwords** | macOS Keychain | Secret Service (GNOME Keyring / KWallet) | Windows Credential Manager |
| **Dialogs** | Native AppKit | `zenity` or `kdialog` | Windows Forms |

## Project layout

```text
.
├── package.blood          # Blood package manifest, FFI symbols, deps
├── package.lock           # Pinned dependency revisions & hashes
├── src/
│   ├── main.blood         # Entry point (CLI + tray/menu bar app)
│   ├── core/              # Pure logic (testable without OS/VPN)
│   │   ├── model.blood    # Servers, config.json schema & validation
│   │   ├── parse.blood    # openfortivpn/openconnect parser + SIMD prefilter
│   │   ├── health.blood   # Probe tracker & 32-bit wrapping traffic counters
│   │   ├── stats.blood    # 90-day session history & summaries
│   │   └── engine.blood   # Pure tunnel state machine
│   ├── runtime/           # OS & process integration
│   │   ├── host.blood     # Dedicated engine thread, lazy workers, log pipeline
│   │   ├── files.blood    # Paths, atomic state.json, config locking
│   │   ├── socket.blood   # Unix domain socket / Windows localhost RPC
│   │   ├── net.blood      # sysctl / /proc/net / ICMP ping / network change watch
│   │   ├── helper.blood   # Privileged helper scripts & sudoers installer
│   │   └── vault.blood    # Keychain / Secret Service / Credential Manager
│   └── ui/                # Menu bar / tray UI and CLI
│       ├── app.blood      # Main thread event loop & macOS sleep/quit observers
│       ├── menu.blood     # Menu bar / tray items & actions
│       ├── icon.blood     # Procedural menu bar icon renderer
│       ├── form.blood     # Native macOS AppKit server form
│       ├── dialogs.blood  # Linux (zenity/kdialog) & Windows dialogs
│       └── cli.blood      # `fortibar <command>` CLI
├── tests/                 # Unit & system tests (`blood test`)
├── sim/                   # No-VPN simulator & end-to-end check (`sim/check.sh`)
├── assets/                # macOS, Linux and Windows icons
├── scripts/               # macOS `.app` build & icon scripts
└── build_dmg.sh           # macOS `.dmg` builder
```

## Build and test

Requires [Blood](https://github.com/anomalyco/blood) `0.0.30`.

```bash
blood test                                         # 57 unit & system tests
sim/check.sh                                       # 36 end-to-end checks against sim/helper.sh
./scripts/build_app.sh                             # macOS: build/FortiBar.app
./build_dmg.sh                                     # macOS: FortiBar_vX.Y.Z.dmg
blood build fortibar.main --opt 3 -o fortibar      # Linux
install -Dm755 fortibar ~/.local/bin/fortibar
install -Dm644 assets/fortibar.svg ~/.local/share/icons/hicolor/scalable/apps/fortibar.svg
install -Dm644 assets/fortibar.desktop ~/.local/share/applications/fortibar.desktop

# Windows with Node.js
blood build fortibar.main --opt 3 -o FortiBar-raw.exe
npx --yes resedit-cli@3.1.1 FortiBar-raw.exe FortiBar.exe --icon assets/fortibar.ico
```

`blood check` on its own refuses seven unused helpers in Blood's `objc` package; check specific files instead (e.g. `blood check src/main.blood`).

On macOS, `scripts/build_app.sh` signs with an `Apple Development` certificate from your keychain (else `FortiBar Self-Signed`, else ad hoc).

## Installation (macOS)

### Homebrew

```bash
brew trust qaralabs/tap
brew install --cask qaralabs/tap/fortibar
```

### Root permission

`openfortivpn` needs root to create the tunnel interface. Choose **Set Up Permission…** from the menu (or run `fortibar permission install`) to install:

- `/Library/PrivilegedHelperTools/com.romanvassilchenko.FortiBar/` (`fortibar-helper` + relinked copy of `openfortivpn` on macOS; `/usr/lib/fortibar/fortibar-helper` on Linux)
- `/etc/sudoers.d/fortibar` (validated with `visudo`, read-only)

`sudo` only invokes `fortibar-helper`, which validates every argument and config key (`host`, `port`, `username`, `password`, `trusted-cert`, `--no-routes --no-dns`) and passes the config on stdin so passwords never touch disk.

## Command line

The app binary doubles as the `fortibar` CLI:

```bash
fortibar list                     # servers and their state
fortibar status [--json]          # active tunnels (time, IP, interface, routes)
fortibar connect office           # name, unique prefix or id; waits until up
fortibar disconnect office        # or: disconnect --all
fortibar logs -f                  # tunnel log output

fortibar add "Branch" --host vpn.example.com --port 10443 --user me --password \
    --no-routes-dns --route 10.20.30.0/24
fortibar edit branch --add-route 10.40.0.0/16 --auto-connect --auto-reconnect
fortibar show branch
fortibar remove branch --yes      # also deletes the saved password
fortibar settings --allow-multiple on
fortibar permission update
```

Exit codes: `0` success, `1` failed, `2` usage / unknown server, `3` FortiBar is not running.

## Configuration

- **macOS**: `~/Library/Application Support/FortiBar/config.json`, log in `~/Library/Logs/FortiBar/fortibar.log`
- **Linux**: `~/.config/fortibar/config.json`, log in `~/.local/state/fortibar/fortibar.log`
- **Windows**: `%APPDATA%\FortiBar\config.json`, log in `%LOCALAPPDATA%\FortiBar\fortibar.log`

Config, stats, Keychain item, command socket and root helper formats are 100% compatible with earlier Swift releases of FortiBar.

## Performance (Apple M4, fake gateway)

| Metric | Swift (legacy) | Blood (optimized) | Improvement |
|---|---:|---:|---:|
| Start until ready | 86.0 ms | **6.5 ms** | **13.1× faster** |
| Idle CPU / min (3 tunnels) | 14.0 ms | **4.7 ms** | **3.0× lower** |
| Wake-ups / min (3 idle) | 24 | **20** (0 pkg idle) | **1.2× fewer** |
| 200,000 log lines (CPU) | 4,150 ms | **36.0 ms** | **115× faster** |
| `fortibar list` | 5.8 ms | **4.3 ms** | **1.3× faster** |
| Memory (idle / 3 tunnels) | 16.3 / 17.7 MB | **13.3 / 14.7 MB** | **17–18% less** |
| Binary size | 1.35 MB | **1.13 MB** | **16% smaller** |
| Clean build | 14 s | **2.8 s** | **5.0× faster** |

## Attribution

FortiBar is inspired by and forked from [OpenFortiMac](https://github.com/rempairamore/OpenFortiMac) by [@rempairamore](https://github.com/rempairamore), licensed under GNU GPL v3.0 (see [LICENSE](LICENSE)). Uses [blood-menubar](https://github.com/lucilu1320/blood-menubar) and [blood-credentials](https://github.com/msalexms/blood-credentials) (both MIT).
