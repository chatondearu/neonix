---
title: "chore(security): post-quantum hardening actions"
status: backlog
priority: P2
updated: 2026-12-23
---

## Goal

Reduce "harvest now, decrypt later" exposure of committed secrets and remote links.

## Steps

In this order:

1. [ ] agenix secrets: rotate the Coolify token and the llama-swap key periodically, or move to an age post-quantum identity and then rotate. Do not commit new long-lived secrets before that migration.
2. [ ] Upgrade Headscale to >= 0.29.8 on Motoko first, then Tailscale to >= 1.106.
3. [ ] NAS SSH: OpenSSH 8.2 has no configuration fix, so reach the NAS over the tailnet (see [[board/home-lan-remote-access|home LAN remote access]]).
4. [ ] Check the key exchange (KEX) algorithm negotiated with Motoko.

## Acceptance

- [ ] Both secrets have been rotated, and a rotation period or a post-quantum identity is in place
- [ ] Tailnet peers report a hybrid post-quantum handshake
- [ ] SSH to the NAS goes through the tailnet
- [ ] The KEX negotiated with Motoko is known to be post-quantum, or a follow-up is filed
