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

To use it, set the router's DHCP DNS server to hoststop's LAN address. Then a new app works at home
as soon as it's added to `apps.nix`. The rewrites sit under `filtering:` in the manifest, each with
`enabled: true`; under `dns:` AdGuard ignores them and hands out the public address, which the
router doesn't loop back.

## Unbound (`modules/nixos/services/lan.nix`)

`lanServices.unbound` runs a recursive resolver on `127.0.0.1:5335` as AdGuard's upstream, so lookups
go to the authoritative servers; Cloudflare and Quad9 DoH are the fallback. AdGuard runs on the host
network to reach it. The router keeps DHCP and time.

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
| 25565        | TCP, UDP | Minecraft (mc-router)                            | `modules/nixos/services/pelican`       |
| 22           | TCP      | Forgejo over SSH, LAN only                       | `lan.tcp` in `apps.nix`                |
| 6881         | TCP, UDP | qBittorrent peers (forward on the router)        | `lan.*` / router                       |

Anything else the k3s apps need on the LAN is declared per app with `lan.tcp` or `lan.udp` in
`apps.nix`. Forward 25565 and 6881 on the router to play or seed from outside.
