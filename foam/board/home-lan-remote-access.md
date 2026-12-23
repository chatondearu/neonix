---
title: "feat(nas): remote access to the home LAN via a Headscale subnet router"
status: backlog
priority: P2
updated: 2026-12-23
---

## Goal

Reach the home LAN remotely through the existing Headscale, using a Tailscale subnet router on the Synology NAS.

## Context

- Headscale already runs on Motoko (<https://headscale.neomatix.net>); neo-nix and the Pixel are enrolled. No second Headscale.
- Related: public wildcard `*.tail.neomatix.net` -> `100.64.100.1` for services on Motoko.

## Steps

1. Add a Tailscale stack in `hosts/nas`: host network, `/dev/net/tun`, `--login-server`, `--advertise-routes=192.168.1.0/24`, `--accept-dns=false`.
2. Create a preauth key.
3. Approve the route on Headscale.
4. Then set up split DNS for `*.home` to Pi-hole.

## To check

- `/dev/net/tun` availability on DSM.
- ACL scope: limit access to the needed IPs.
- Subnet clash on outside networks.
- neo-nix must not accept the route.

## Acceptance

- [ ] An enrolled device outside the LAN reaches the needed LAN IPs
- [ ] `*.home` names resolve remotely through Pi-hole
- [ ] ACLs limit access to the needed IPs
- [ ] neo-nix does not accept the advertised route
