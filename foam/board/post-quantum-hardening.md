---
title: "chore(security): post-quantum hardening actions"
status: backlog
priority: P2
updated: 2026-12-26
---

## Goal

Reduce "harvest now, decrypt later" exposure of committed secrets and remote links.

Plan: [[../plans/PLAN-post-quantum-migration]] (decisions D1 to D7 taken on 2026-12-26).

Next step: phase 1. ADR (agenix to sops-nix, PQ-only recipients), then a throwaway test that a dummy secret decrypts at activation with a PQ identity. Phase 0 comes first.

## Steps

In this order:

1. [ ] Phase 0: fix the `.certbot` ignore rule. Do not commit new long-lived secrets before phase 1.
2. [ ] Phase 1: move agenix secrets to sops-nix with post-quantum age recipients, then rotate the Coolify token and the llama-swap key. Phase 1b: same recipients change in the Motoko ops repo.
3. [ ] Phase 2: Headscale >= 0.29.8 first, then Tailscale >= 1.106; reach the NAS over the tailnet (see [[board/home-lan-remote-access|home LAN remote access]]); check the key exchange negotiated with Motoko.
4. [ ] Phase 3: hybrid TLS key exchange on every endpoint; certificate tool fixes.
5. [ ] Phase 4 (deferred): ML-DSA private PKI pilot, only once clients and servers support it.

## Acceptance

- [ ] Both secrets are encrypted to post-quantum recipients only and have been rotated
- [ ] Tailnet peers report a hybrid post-quantum handshake
- [ ] SSH to the NAS goes through the tailnet
- [ ] The KEX negotiated with Motoko is known to be post-quantum, or a follow-up is filed
- [ ] The negotiated TLS group of each endpoint is recorded, and failures have a follow-up
