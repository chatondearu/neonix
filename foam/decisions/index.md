# Architecture Decision Records

Status values: `proposed` | `accepted` | `deprecated` | `superseded`.

## Index

| ID | Title | Status | Tags |
| -- | ----- | ------ | ---- |
| [[ADR-001-llama-swap-lan-auth\|ADR-001]] | llama-swap LAN access with authentication | accepted | #security #ai |
| [[ADR-002-synology-declarative-docker\|ADR-002]] | Synology NAS declarative Docker stacks | accepted | #deployment #architecture |
| [[ADR-003-nvme-system-migration\|ADR-003]] | Migrate neo-nix root from SATA SSD to a new NVMe | accepted | #architecture #deployment #storage |
| [[ADR-004-luks-lvm-hibernate\|ADR-004]] | LUKS + LVM root layout with encrypted swap for hibernate | accepted | #architecture #storage #deployment |
| [[ADR-005-aitools-from-flake\|ADR-005]] | Install ai-dev-kit from the flake input | accepted | #architecture #ai #deployment |
| [[ADR-006-ptt-streaming-whisper-stream\|ADR-006]] | PTT streaming STT via whisper-stream | accepted, happy path superseded by ADR-007 | #stt #ai #dictation |
| [[ADR-007-full-clip-dictation\|ADR-007]] | Full-clip dictation, then text correction | accepted | #stt #ai #dictation |
| [[ADR-008-claude-grok-cli-pins\|ADR-008]] | Pin Claude Code and Grok Build CLIs in the flake | accepted | #architecture #ai #deployment |
| [[ADR-009-reject-strata\|ADR-009]] | Keep llama-swap + llama.cpp, reject Strata | accepted | #ai #architecture |

## Template

Copy [[ADR-template|ADR-template]] → `ADR-NNN-short-slug.md`, number sequentially.
