---
title: "feat(dictation-ptt): transcribe the full clip with warm whisper.cpp and paste"
status: in-progress
priority: P0
updated: 2026-12-03
github_issue: 49
---

## Goal

On release, transcribe the recorded clip with whisper.cpp and paste it, restoring the clipboard.

## Acceptance

- [ ] `auto` does not start `whisper-stream`
- [ ] Release uses whisper.cpp on the whole clip and pastes
- [ ] Clipboard is restored
- [ ] Wyoming faster-whisper and Parakeet are not enabled
