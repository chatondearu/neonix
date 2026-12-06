#!/usr/bin/env python3
"""POST a WAV to whisper.cpp /inference, then apply the lexicon and cleanup."""

from __future__ import annotations

import argparse
import os
import subprocess
import sys
from pathlib import Path

import httpx

from dictation_lexicon import (
    DEFAULT_LLM_MODEL,
    DEFAULT_LLM_URL,
    INVALID_LEXICON_NOTICE,
    LLM_TIMEOUT_SECONDS,
    cleanup_transcript,
    finish_transcript,
    initial_prompt,
    lexicon_path,
    load_api_key,
    load_lexicon,
)


class TranscribeError(RuntimeError):
    pass


def transcribe_file(
    wav_path: Path,
    base_url: str,
    *,
    language: str | None = "fr",
    timeout: float = 60.0,
    prompt: str | None = None,
) -> str:
    url = base_url.rstrip("/") + "/inference"
    data: dict[str, str] = {"response_format": "json"}
    if language:
        data["language"] = language
    if prompt:
        data["prompt"] = prompt
    with httpx.Client(timeout=timeout) as client:
        with wav_path.open("rb") as fh:
            files = {"file": (wav_path.name, fh, "audio/wav")}
            resp = client.post(url, data=data, files=files)
        try:
            resp.raise_for_status()
        except httpx.HTTPError as exc:
            raise TranscribeError(f"{exc} body={resp.text[:500]}") from exc
        payload = resp.json()
        text = (payload.get("text") or "").strip()
        return text


def notify_critical(body: str) -> None:
    # Same replace-id as dictation-ptt.sh so a second notice replaces the first.
    print(f"Dictation: {body}", file=sys.stderr)
    try:
        subprocess.run(
            ["notify-send", "-r", "991031", "-u", "critical", "-a", "Dictation", "Dictation", body],
            check=False,
        )
    except OSError:
        return


def main() -> int:
    args = _parse_args()
    loaded = load_lexicon(lexicon_path())
    if loaded.invalid:
        notify_critical(INVALID_LEXICON_NOTICE)
    try:
        text = transcribe_file(
            args.wav,
            args.base_url,
            language=args.language or None,
            timeout=args.timeout,
            prompt=initial_prompt(loaded.lexicon),
        )
    except Exception as exc:  # noqa: BLE001
        print(f"transcription failed: {exc}", file=sys.stderr)
        return 1
    if not text:
        print("empty transcript", file=sys.stderr)
        return 2
    paste = finish_transcript(
        text,
        loaded.lexicon,
        cleanup=lambda replaced, lexicon: cleanup_transcript(
            replaced,
            lexicon,
            url=os.environ.get("DICTATION_LLM_URL", DEFAULT_LLM_URL),
            model=os.environ.get("DICTATION_LLM_MODEL", DEFAULT_LLM_MODEL),
            api_key=load_api_key(),
            timeout=LLM_TIMEOUT_SECONDS,
            log=lambda message: print(message, file=sys.stderr),
        ),
    )
    for notice in paste.notices:
        notify_critical(notice)
    if not paste.text:
        print("empty transcript", file=sys.stderr)
        return 2
    print(paste.text)
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser()
    parser.add_argument("wav", type=Path)
    parser.add_argument("--base-url", required=True)
    parser.add_argument("--language", default="fr")
    parser.add_argument("--timeout", type=float, default=60.0)
    return parser.parse_args()


if __name__ == "__main__":
    raise SystemExit(main())
