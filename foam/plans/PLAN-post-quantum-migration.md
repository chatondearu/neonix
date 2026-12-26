# PLAN — Post-quantum migration (secrets, links, certificates)

- **Status**: approved (decisions D1 to D7 taken on 2026-12-26)
- **PRD**: none. The contract is the card [[../board/post-quantum-hardening|post-quantum hardening]]
- **Date**: 2026-12-25

## Summary

Protect long-lived secrets and remote links against "harvest now, decrypt later"
(HNDL), move secrets to sops with post-quantum (PQ) age recipients, and prepare
the certificate tooling for PQ signatures without breaking any client.

Two different problems, two priorities:

| Problem | Attack | Urgency | PQ answer today |
| ------- | ------ | ------- | --------------- |
| Encryption and key exchange | HNDL: record now, decrypt later | Now | ML-KEM hybrids: usable |
| Signatures and certificates | Forgery, only once a quantum computer exists | Later | ML-DSA: private PKI only, patchy |

A PQ certificate does **not** protect recorded traffic. Hybrid key exchange
(X25519MLKEM768) does, and it works with today's ECDSA certificates.

## Constraints (from ADRs)

| ADR | Constraint |
| --- | ---------- |
| [[../decisions/ADR-001-llama-swap-lan-auth\|ADR-001]] | llama-swap API key stays a host secret, injected at runtime |
| [[../decisions/ADR-002-synology-declarative-docker\|ADR-002]] | NAS is DSM plus Docker stacks pushed over SSH, not NixOS |
| [[../decisions/ADR-004-luks-lvm-hibernate\|ADR-004]] | Root and swap on LUKS; this is where PQ identity files rest |

No ADR covers the secrets tool. Phase 1 adds one (agenix to sops-nix).

## Scope

In: the inventory, secrets tooling, certificate issuance, storage and use, the
certificate tool, rollout and rollback.

Out: ML-DSA on the public web, SSH signature migration, disk re-encryption.
Changes to the Motoko ops repo are listed here but land in that repo.

## 1. Inventory of public-key crypto

| Use | Where | Algorithm today | HNDL | PQ option | Action |
| --- | ----- | --------------- | ---- | --------- | ------ |
| Secrets at rest, this repo (public) | `secrets/*.age`, agenix | SSH ed25519 recipient | **High** | age ML-KEM-768 + X25519 | Phase 1 |
| Secrets at rest, Motoko ops (private repo) | sops + age | X25519 | Medium | same | Phase 1b |
| Tailnet (WireGuard, Headscale) | `system/tailscale.nix` | Curve25519 | Medium | Tailscale >= 1.106 on both peers, Headscale >= 0.29.8 | Phase 2 |
| SSH neo-nix to NAS | `hosts/nas` | classical KEX (OpenSSH 8.2) | Low to medium | none on DSM; hybrid tunnel | Phase 2 |
| SSH to Motoko | `hosts/motoko` | not checked | Unknown | OpenSSH >= 9.9 | Phase 2 |
| SSH into neo-nix, mbp, pi-sound | NixOS `sshd` | hybrid KEX by default, classical user and host keys | No (neo-nix) | done | none |
| Git over SSH to GitHub | flake inputs, pushes | `sntrup761x25519` offered | No | done | none |
| Git commit and tag signing | `dev/default.nix` | SSH ed25519 | No | GitHub lists no PQ type | watch |
| GPG signing key helper | `virtual-envs/gh-gpg-key` | Ed25519 | No | none for GitHub | watch |
| Public TLS (custom domains) | certbot, reverse proxies | ECDSA certificates | KEX only | hybrid KEX; MTC in 2027 | Phase 3 |
| NAS web and reverse proxy TLS | DSM | ECDSA, classical KEX assumed | Yes, over untrusted networks | none confirmed in DSM | Phase 3 |
| Sunshine / Moonlight pairing | `gaming/gamestream.nix` | self-signed, classical (not checked) | Low, LAN | none known | accept |
| WiVRn headset link | `gaming/vr` | not checked | Low, LAN | unknown | accept |
| Secure Boot | `system/boot.nix` (limine) | firmware signatures (RSA) | No | firmware dependent | accept |
| Nix binary cache signatures | `nix.nix`, `nixos/common/nix.nix` | Ed25519 | No | upstream | accept |
| Disk | LUKS | symmetric | No | AES-256 is enough | check cipher once |

## 2. Secrets: from agenix to sops-nix

### Current state

- This repo uses **agenix**, not sops: two files, one recipient, the neo-nix SSH
  host key. SSH keys cannot be PQ recipients.
- The Motoko ops repo already uses **sops + age** with X25519 recipients.

### Versions

| Component | nixos-26.05 | nixos-unstable | Needed |
| --------- | ----------- | -------------- | ------ |
| age | 1.3.2 | 1.4.0 | >= 1.3.0 [1][2] |
| sops | 3.13.3 | 3.13.3 | >= 3.12.1 [3] |

- age 1.3.0 added `age1pq1...` recipients (`age-keygen -pq`). 1.4.0 makes PQ
  the `age-keygen` default and warns on classical keys [1].
- sops 3.12.0 added PQ identities; 3.12.1 is the first complete release [3].
- sops-nix documents `age1pq1` keys, and warns that one classical recipient on a
  file removes the PQ property [4]. Its `go.mod` pins age 1.3.1 [5].
- agenix PQ support is a draft PR, not merged [6].

So nixos-26.05 is enough. Do not move age or sops to unstable for this.

### Target layout

```
.sops.yaml                  # PQ recipients only
secrets/<host>/<name>.yaml  # sops files
```

| Identity | Stored | Used for |
| -------- | ------ | -------- |
| Host (one per host that reads secrets) | `/var/lib/sops-nix/key.txt`, root 0400, on LUKS | activation |
| Operator | user config dir, 0400, on LUKS | editing with `sops` |
| Recovery | offline only | rebuilding after disk loss |

- Never mix classical and `age1pq1` recipients in one `creation_rules` entry.
  A CI check enforces it.
- Set `sops.age.keyFile`; set `sops.age.sshKeyPaths = []` and
  `sops.gnupg.sshKeyPaths = []` so no classical key is imported.
- Rotate values **after** re-encryption. Old ciphertexts stay in public git
  history, so only rotation makes them worthless.

## 3. Certificates

### What can be issued (checked 2026-12-25)

| Component | ML-DSA status |
| --------- | ------------- |
| Public CAs | None issue ML-DSA TLS certificates. Chrome plans no PQ X.509 in its root store and goes with Merkle Tree Certificates (MTC) [7]. Let's Encrypt aims for MTC general availability in early February 2027 [8] |
| OpenSSL | ML-DSA since 3.5 [9][10]; 26.05 ships 3.6. Signing a CSR chain with it: verify in the pilot |
| step-ca / step CLI | step-ca 0.31.0 (needs a Go 1.27 build); CLI 0.31.0 [11][12]. 26.05 has 0.29.0 / 0.30.2, unstable 0.31.0 / 0.31.1. The Go version of the nixpkgs build is not checked |
| Certbot | No ML-DSA key type in the changelog up to 5.12.1 [13] |
| nginx | Several certificates of different types since 1.11.0 [14]; ML-DSA not stated in its docs or recent changelog |
| Caddy | ML-DSA support not found [15] |
| Traefik | Serves ML-DSA files since 3.7.17 [16]; only one certificate per name, so no ECDSA fallback [17] |
| Chrome | ML-DSA for private PKI only [7] |
| Firefox | ML-DSA in TLS for private PKI [18] |
| Apple, Android | not verified |
| DSM | No Synology statement on ML-DSA or hybrid TLS found [19] |

### Policy

1. **Public names:** stay on ECDSA from a public CA. Revisit when MTC is
   generally available and the ACME client supports it.
2. **Key exchange everywhere:** make each TLS endpoint negotiate
   X25519MLKEM768. Go-based proxies do it by default [20]; nginx needs an
   OpenSSL that has it (3.5+) [14].
3. **Private PKI with ML-DSA:** optional pilot, not production, until every
   client of a name accepts ML-DSA.

### What goes in sops

| Item | In sops? | Why |
| ---- | -------- | --- |
| DNS API token for ACME DNS-01 | Yes | long-lived secret |
| ACME certificate keys renewed on a server | No | the server's ACME client owns them |
| ACME certificate key pushed by hand (DSM) | Yes, PQ recipients | it travels from neo-nix |
| Private CA intermediate key | Yes, PQ recipients, plus a passphrase | long-lived |
| Private CA root key | No, offline | |
| Certificates (public part) | plain files | not secret |

TLS material and hostnames go in a **private** repository, not in this public
one (decision D3).

### How each configuration consumes it

| Consumer | How |
| -------- | --- |
| neo-nix, mbp | `sops.secrets."tls/<name>/key" = { sopsFile; format = "binary"; owner; mode; restartUnits; };` the service reads `config.sops.secrets.<name>.path`. Private root via `security.pki.certificateFiles`. mbp first needs the sops-nix module and its own identity |
| Motoko | ops repo decrypts with sops at deploy time into a root-only runtime dir; its proxy reads the files |
| NAS | neo-nix decrypts into a tmpfs and pushes over SSH (through the tailnet), then imports into DSM or mounts into a proxy container. ECDSA only for DSM |
| pi-sound | no TLS service: nothing |
| Phones | install the private root by hand, only if the pilot is kept |

## 4. Certificate tool changes

Keep one copy, `virtual-envs/certbot`, and retire any other. Changes:

1. Fix `.gitignore`: it lists `.cerbot`, so `.certbot/` (ACME account key) is
   not ignored in this **public** repo.
2. Write one directory per certificate (`certs/<name>/`). Today each renewal
   overwrites the previous domain's files.
3. Make renewal unattended: `--manual` without an auth hook cannot renew.
   Use a DNS plugin or hook, token read from sops.
4. State the key type explicitly (`--key-type ecdsa --elliptic-curve ...`);
   certbot 5.11 changed its default to P-384 [13]. Check DSM accepts it.
5. Store private keys with sops (binary format) and delete the plaintext copy.
6. Add `ssl-deploy <nas|motoko> <name>`, and print the signature algorithm and
   expiry in `ssl-info`.
7. Add a `private` profile (step CLI): `--kty ecdsa|mldsa`, separate output,
   never used for public names.
8. Merge `flake.nix` and `shell.nix` scripts so they cannot drift.
9. One test: two issuances against the ACME staging server keep both outputs.

For MTC later: the client must support it. Re-evaluate certbot against lego or
the proxy's built-in ACME then, not now.

## 5. Phases

Order is by risk. Each phase is one PR (or one manual operation).

### Phase 0 — hygiene (S)

- [ ] Fix the `.certbot` ignore rule and check that nothing is tracked
- [ ] No new long-lived secret is committed until phase 1 is done
- [ ] D7: if the Coolify token is reachable from the internet, **rotate** it now
      (maintainer)

### Phase 1 — sops-nix with PQ recipients (M)

- [ ] ADR: agenix to sops-nix, PQ-only recipients
- [ ] Throwaway test: a VM or dummy secret decrypts at activation with a PQ
      identity on nixos-26.05
- [ ] Add sops-nix, generate identities (maintainer), back up the recovery key
- [ ] Re-encrypt both secrets; consumers read `config.sops.secrets.*.path`
- [ ] CI check: every recipient starts with `age1pq1`
- [ ] Switch, verify llama-swap auth and the Coolify sync unit
- [ ] **Rotate** the llama-swap key and the Coolify token
- [ ] Follow-up PR: remove agenix

Rollback: previous NixOS generation; agenix files stay until the follow-up PR.
After rotation, rolling back also needs the old values re-issued, so rotate only
once the new path is verified.

### Phase 1b — Motoko ops recipients (S, other repo)

- [ ] Add PQ identities, switch recipients, `sops updatekeys`, then
      `sops rotate` and rotate the values

Rollback: keep the old identity file until every host decrypts.

### Phase 2 — links (S to M)

- [ ] Headscale >= 0.29.8 first, then Tailscale >= 1.106 (26.05 ships 1.104.5:
      use the unstable package) [21]
- [ ] `tailscale status --verbose` shows `hybrid-pq`
- [ ] NAS on the tailnet; SSH to it through the tunnel
      ([[../board/home-lan-remote-access|home LAN remote access]])
- [ ] Read the KEX negotiated with Motoko

Rollback: previous package or generation; keep LAN SSH as the fallback path.

### Phase 3 — TLS key exchange and tool (M)

- [ ] For each TLS endpoint, record the negotiated group
      (`openssl s_client -connect <host>:443 -groups X25519MLKEM768`)
- [ ] Upgrade or reconfigure the endpoints that fail; DSM endpoints are reached
      through the tailnet
- [ ] Certificate tool changes 2 to 9

Rollback: proxy config revert; keep the previous certificate directory and the
DSM certificate until the new one is checked.

### Phase 4 — ML-DSA (deferred)

Gates, all required: the client list of the pilot name accepts ML-DSA; the
server can serve it; nixpkgs builds the CA tool with support.

- [ ] Pilot on one internal name with a throwaway private root
- [ ] Re-check MTC, DSM, GitHub signing keys every 6 months (next: June 2027)

Rollback: reissue ECDSA and remove the private root from trust stores.

## Not possible today

- A browser-trusted PQ certificate from a public CA.
- PQ certificates or hybrid TLS on DSM's own web server (nothing confirmed).
- PQ SSH key exchange with DSM's OpenSSH 8.2.
- ECDSA plus ML-DSA for the same name on Traefik.
- PQ `age` recipients derived from SSH host keys.
- Recalling ciphertexts already published in git history.
- PQ commit signatures that GitHub verifies.

## Decisions

The maintainer accepted all recommendations on 2026-12-26.

| ID | Question | Decision (2026-12-26) |
| -- | -------- | --------------------- |
| D1 | sops-nix, or stay on agenix with a PQ identity workaround? | sops-nix: documented PQ keys, same tool as Motoko |
| D2 | Where do identities live? | Files on LUKS plus one offline recovery key; hardware keys later |
| D3 | Where do TLS keys and hostnames live? | A private repo (the Motoko ops repo or a new one) |
| D4 | Build a private ML-DSA PKI now? | No. Pilot later, after the phase 4 gates |
| D5 | DSM TLS: tailnet only, or a proxy container on the NAS? | Tailnet only; add a proxy only if a client cannot join it |
| D6 | Which certificate tool survives? | `virtual-envs/certbot`; migrate the other's state, then delete it |
| D7 | Rotate now, before the migration? | Rotate the Coolify token if it is reachable from the internet; rotate again after phase 1 |

## Risks and mitigations

| Risk | Mitigation |
| ---- | ---------- |
| Lost identity, secrets unreadable | offline recovery recipient on every file; secrets can be re-issued |
| A classical recipient sneaks back | CI check |
| Activation fails after the switch | build and test first; previous generation in the boot menu |
| Large PQ recipients (about 2 KB) bloat files | acceptable for this volume |
| Hybrid KEX breaks an old client or middlebox | hybrids are offered beside X25519, not forced |

## Test plan

Seams: files under `/run/secrets`, the two consuming units, `tailscale status`,
the group and signature algorithm seen by a TLS client, `certs/<name>/`.

- [ ] Dummy secret decrypts at activation with a PQ identity only
- [ ] Recipient CI check fails on a classical recipient
- [ ] Tool test (two names, two directories)

## Verification

- [ ] `nixos-rebuild build --flake .#neo-nix`, `alejandra .`
- [ ] ADR recorded, `AGENTS.md` secrets section updated
- [ ] Card acceptance ticked

## Sources

1. https://github.com/FiloSottile/age/releases
2. nixpkgs `package.nix` files on branches `nixos-26.05` and `nixos-unstable`: https://github.com/NixOS/nixpkgs
3. https://github.com/getsops/sops/blob/main/CHANGELOG.md
4. https://github.com/Mic92/sops-nix
5. https://github.com/Mic92/sops-nix/blob/master/go.mod
6. https://github.com/ryantm/agenix/pull/468
7. https://blog.google/security/cultivating-a-robust-and-efficient-quantum-safe-https/
8. https://letsencrypt.org/2026/12/03/crypto-algorithms
9. https://openssl-library.org/post/2025-04-08-openssl-35-final-release/
10. https://docs.openssl.org/3.5/man7/EVP_PKEY-ML-DSA/
11. https://github.com/smallstep/certificates/blob/master/CHANGELOG.md
12. https://github.com/smallstep/cli/blob/master/CHANGELOG.md
13. https://github.com/certbot/certbot/blob/main/certbot/CHANGELOG.md
14. https://nginx.org/en/docs/http/ngx_http_ssl_module.html
15. https://caddyserver.com/docs/caddyfile/directives/tls
16. https://github.com/traefik/traefik/issues/13782
17. https://github.com/traefik/traefik/issues/14520
18. https://blog.mozilla.org/en/mozilla/post-quantum-transition/ , https://bugzilla.mozilla.org/show_bug.cgi?id=2100583
19. https://community.synology.com/enu/forum/12/post/196008 (unanswered request), https://www.synology.com/en-global/releaseNote/DSM
20. https://doc.traefik.io/traefik/reference/routing-configuration/http/tls/tls-options/
21. https://tailscale.com/blog/pqc-key-exchange , https://github.com/juanfont/headscale/releases/tag/v0.29.8
