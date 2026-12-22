# vars

`vars/vars.toml` holds the values that say whose machines these are. The flake reads it
directly; change a value, commit it, and the next `rebuild` (or auto-rebuild) uses it.

| Value                 | What it is                                                         |
|-----------------------|--------------------------------------------------------------------|
| `username`            | your login, also the git and service admin name                    |
| `email`               | git commits, ACME, Pocket ID and the app admins                    |
| `domain`              | the zone hoststop serves its apps under                            |
| `repo`                | this repo's https URL; auto-rebuild polls it, git pushes over ssh  |
| `lan.address`         | hoststop's static address (the other hosts use DHCP)               |
| `lan.gateway`         | the router: gateway and DNS for hoststop                           |
| `lan.subnet`          | the LAN, let straight in past Cloudflare                           |
| `lan.dhcp_range`      | first and last host number AdGuard's DHCP leases (`[50, 150]`)      |
| `accounts.leetcode`   | your LeetCode username, for the dashboard streak tile              |
| `accounts.typemonkey` | your Monkeytype username, for the dashboard streak tile            |
| `wireguard.<host>`    | each host's wg0 public key; `scripts/wireguard/peer.sh` sets it    |

None of these are secrets. Real secrets (tokens, keys, passwords) go through `rebuild.secrets`
and the sealed Secrets, never into the repo.
