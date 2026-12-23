# Networking

## Public names

Cloudflare DNS points the apex and `*.<domain>` at hoststop. The k3s DDNS job (`k3s.ddns`) keeps
that record current. Apps are proxied by nginx (`modules/nixos/services/proxy.nix`) with TLS.

- Web apps go through Cloudflare, which only passes HTTP(S).
- Records marked DNS-only skip Cloudflare: `mc` and `*.mc` for Minecraft, and git over SSH.

## LAN address and DNS

hoststop has a static LAN address, set in `vars.toml` (`lan.*`, see [vars.md](vars.md)). Its
`networking.networkmanager` profile is in `hosts/hoststop/network.nix`.

AdGuard Home (k3s, `manifests/adguard.yaml`) answers DNS on the LAN and blocks the lists it declares. Its `rewrites` map each proxied
name to hoststop's LAN address, so at home:

- Apps are reached directly, faster, and without the 100 MB Cloudflare upload limit.
- Git over SSH works: `git clone git@git.<domain>:<user>/<repo>.git`.

With `lanServices.dhcp` on, AdGuard is also the LAN's DHCP server and hands itself out as DNS, so a
new app works at home as soon as it's added to `apps.nix`. Without it, set the router's DHCP DNS
server to hoststop's LAN address.

## LAN services (`modules/nixos/services/lan.nix`)

Turned on in `hosts/hoststop/default.nix` under `lanServices`:

| Option    | What                                                                                 |
|-----------|--------------------------------------------------------------------------------------|
| `dhcp`    | AdGuard's DHCP on facter's wired NIC: `lan.dhcp_range` (`.50`–`.150`), 24 h leases, `<device>.lan` names |
| `unbound` | Recursive resolver on `127.0.0.1:5335`, AdGuard's upstream; Cloudflare and Quad9 DoH become the fallback |
| `ntp`     | chrony serves time to the LAN; DHCP option 42 points devices at it                    |
| `netboot` | Pixiecore answers PXE boots with netboot.xyz, beside AdGuard's DHCP (proxyDHCP)      |

- AdGuard runs on the host network for DHCP's broadcasts. Its config is rewritten on each start, so
  DHCP settings live in the manifest; **static leases** are set in the UI (Settings → DHCP) and kept.
- A pod restart is about 30 s without DHCP; devices keep their address, only a joining one waits.
- Turn the router's DHCP off when this goes live: AdGuard won't serve next to another server.
  Back out by turning it on again and setting `dhcp.enable = false`.
- Give machines fixed addresses outside `.50`–`.150` (static leases, or set on the device).

## CrowdSec (`modules/nixos/services/crowdsec.nix`)

Reads nginx's access logs and sshd's journal and bans attackers in iptables for 4 h. Private
ranges (LAN, wg0, pods) are never banned. The community blocklist is off: its registration runs
in `crowdsec-setup`, which the engine reruns every minute, so one failed registration looped.

| I want to…              | Run                                              |
|-------------------------|--------------------------------------------------|
| See current bans        | `sudo cscli decisions list`                      |
| Unban an address        | `sudo cscli decisions delete --ip <ip>`          |
| See what it detected    | `sudo cscli alerts list`                         |
| Check it reads the logs | `sudo cscli metrics`                             |

## WireGuard (wg0)

hoststop listens on UDP 51820 and is the only server. The desktops dial in, and SSH to hoststop over
`10.100.0.1`. Config: `hosts/hoststop/default.nix` (server) and `hosts/<desktop>/default.nix` (client).

- Each host's private key lives root-only in `/var/secrets/wireguard/wg0.key`. Install and `rebuild`
  make it with `scripts/wireguard/genkey.sh` and store its public key under `[wireguard]` in `vars.toml`.
- Other hosts' public keys are asked for, and can be left empty; add them later with `scripts/wireguard/peer.sh`.
- A peer with an empty public key is left out until its key is set.

Add a peer with `scripts/wireguard/peer.sh` (see its usage line) and rebuild hoststop.

## Ports

| Port         | Proto    | For                                              | Opened by                              |
|--------------|----------|--------------------------------------------------|----------------------------------------|
| 80, 443      | TCP      | Web apps                                         | `modules/nixos/services/proxy.nix`     |
| 51820        | UDP      | WireGuard                                        | `modules/nixos/services/wireguard.nix` |
| 53, 853      | TCP, UDP | AdGuard DNS, DoT and DoQ, LAN only               | `lan.tcp` / `lan.udp` in `apps.nix`    |
| 67           | UDP      | AdGuard DHCP                                     | `lan.udp` in `apps.nix`                |
| 123          | UDP      | chrony (NTP)                                     | `lan.nix`                              |
| 69, 4011, 8079 | UDP, TCP | Pixiecore (TFTP, proxyDHCP, HTTP)              | `lan.nix`                              |
| 25565        | TCP, UDP | Minecraft (mc-router)                            | `modules/nixos/services/pelican`       |
| 22           | TCP      | Forgejo over SSH, LAN only                       | `lan.tcp` in `apps.nix`                |
| 6881         | TCP, UDP | qBittorrent peers (forward on the router)        | `lan.*` / router                       |

Anything else the k3s apps need on the LAN is declared per app with `lan.tcp` or `lan.udp` in
`apps.nix`. Forward 25565 and 6881 on the router to play or seed from outside.
