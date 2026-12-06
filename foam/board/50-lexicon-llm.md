---
title: "feat(dictation-ptt): apply a lexicon, then a local LLM cleanup"
status: done
priority: P0
updated: 2026-12-06
github_issue: 50
---

## Goal

Apply an exact lexicon, then clean the text with llama-swap without paraphrasing.

## Acceptance

- [ ] Lexicon hints and exact replacements work
- [ ] LLM failure still pastes the lexicon transcript
- [ ] The bearer is never logged
