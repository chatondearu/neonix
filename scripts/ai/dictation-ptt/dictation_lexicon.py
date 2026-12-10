"""Exact lexicon replacements and a text-only llama-swap cleanup."""

from __future__ import annotations

import json
import os
import re
from collections.abc import Callable, Mapping
from dataclasses import dataclass
from pathlib import Path

import httpx

DEFAULT_LLM_URL = "http://127.0.0.1:9292/v1/chat/completions"
DEFAULT_LLM_MODEL = "nemotron-3.5-bolt:e4b-q4"
LLM_TIMEOUT_SECONDS = 20.0
AGENIX_KEY_FILE = Path("/run/agenix/llama-swap-api-key")
INVALID_LEXICON_NOTICE = "Lexique JSON invalide, ignoré."
CLEANUP_NOTICE = "Nettoyage local indisponible. Transcription corrigée collée."


@dataclass(frozen=True)
class Lexicon:
    words: tuple[str, ...] = ()
    replacements: tuple[tuple[str, str], ...] = ()


@dataclass(frozen=True)
class LoadedLexicon:
    lexicon: Lexicon
    invalid: bool


@dataclass(frozen=True)
class Paste:
    text: str
    notices: tuple[str, ...]


CleanupFn = Callable[[str, Lexicon], str | None]


def lexicon_path() -> Path:
    override = os.environ.get("DICTATION_LEXICON", "").strip()
    if override:
        return Path(override)
    xdg = os.environ.get("XDG_CONFIG_HOME", "").strip()
    base = Path(xdg) if xdg else Path.home() / ".config"
    return base / "dictation-ptt" / "lexicon.json"


def load_lexicon(path: Path) -> LoadedLexicon:
    """Missing file or `{}` is an empty lexicon. Invalid JSON does not raise."""
    if not path.exists():
        return LoadedLexicon(Lexicon(), False)
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError):
        return LoadedLexicon(Lexicon(), True)
    parsed = _parse_lexicon(data)
    if parsed is None:
        return LoadedLexicon(Lexicon(), True)
    return LoadedLexicon(parsed, False)


def initial_prompt(lexicon: Lexicon) -> str | None:
    words = [word for word in lexicon.words if word.strip()]
    if not words:
        return None
    return ", ".join(words)


def apply_replacements(
    text: str,
    lexicon: Lexicon,
    *,
    keep_existing_to: bool = False,
) -> str:
    """Whole-word, case-insensitive. Longer phrases are tried first.

    `keep_existing_to` skips a match inside a `to` already in `text`
    (case-insensitive) when that `to` is not this match's destination, or
    when the matched text is already that exact `to`. A case-only difference
    that occupies the whole span is written again. A proper substring of the
    same `to` stays, so a `from` inside its own `to` is not expanded twice.
    A match that merely overlaps a span is still replaced. One pass still
    does not rescan the `to` it just wrote.
    """
    ordered = sorted(
        ((src, dst) for src, dst in lexicon.replacements if src),
        key=lambda pair: len(pair[0]),
        reverse=True,
    )
    lookup: dict[str, str] = {}
    parts: list[str] = []
    for src, dst in ordered:
        key = src.casefold()
        if key in lookup:
            continue
        lookup[key] = dst
        parts.append(re.escape(src))
    if not parts:
        return text
    pattern = re.compile(
        r"(?<!\w)(?:" + "|".join(parts) + r")(?!\w)",
        re.IGNORECASE,
    )
    spans = _existing_to_spans(text, lexicon) if keep_existing_to else ()

    def repl(match: re.Match[str]) -> str:
        # Keep the matched token if folding does not line up; never raise mid-paste.
        dest = lookup.get(match.group(0).casefold())
        if dest is None:
            return match.group(0)
        if spans and _contained(match.start(), match.end(), match.group(0), dest, spans):
            return match.group(0)
        return dest

    return pattern.sub(repl, text)


def finish_transcript(transcript: str, lexicon: Lexicon, *, cleanup: CleanupFn) -> Paste:
    replaced = apply_replacements(transcript, lexicon)
    if not replaced.strip():
        return Paste("", ())
    try:
        cleaned = cleanup(replaced, lexicon)
    except Exception:
        # Paste the lexicon text. Do not surface the error: it can carry headers.
        cleaned = None
    if cleaned is None or not cleaned.strip():
        return Paste(replaced, (CLEANUP_NOTICE,))
    # Second pass: do not rewrite a `from` contained in a `to` already present.
    # A `from` the model put back outside those spans is still replaced.
    restored = apply_replacements(
        cleaned.strip(),
        lexicon,
        keep_existing_to=True,
    )
    if not restored.strip():
        return Paste(replaced, (CLEANUP_NOTICE,))
    return Paste(restored, ())


def load_api_key(
    environ: Mapping[str, str] | None = None,
    env_file: Path | None = None,
) -> str | None:
    env = os.environ if environ is None else environ
    direct = env.get("LLAMA_SWAP_API_KEY", "").strip()
    if direct:
        return direct
    path = AGENIX_KEY_FILE if env_file is None else env_file
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return None
    return _value_from_env_file(text)


def cleanup_transcript(
    text: str,
    lexicon: Lexicon,
    *,
    url: str,
    model: str,
    api_key: str | None,
    timeout: float,
    log: Callable[[str], None] = lambda _message: None,
) -> str | None:
    """Return cleaned text, or None when the call fails. Never log the bearer."""
    headers: dict[str, str] = {}
    if api_key:
        headers["Authorization"] = f"Bearer {api_key}"
    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": _system_prompt(lexicon)},
            {"role": "user", "content": text},
        ],
    }
    try:
        # No proxy, netrc, or redirect: those hops would see the bearer.
        with httpx.Client(timeout=timeout, trust_env=False, follow_redirects=False) as client:
            response = client.post(url, json=payload, headers=headers)
    except httpx.TimeoutException:
        log("cleanup timeout")
        return None
    except Exception:
        log("cleanup error")
        return None
    if response.status_code != 200:
        log(f"cleanup http {response.status_code}")
        return None
    try:
        body = response.json()
    except Exception:
        log("cleanup error")
        return None
    content = _message_text(body)
    if content is None or not content.strip():
        log("cleanup empty")
        return None
    log("cleanup http 200")
    return content.strip()


def _existing_to_spans(text: str, lexicon: Lexicon) -> tuple[tuple[int, int, str], ...]:
    """Case-insensitive spans of each `to`, with that exact `to`. Overlapping hits stay separate."""
    spans: list[tuple[int, int, str]] = []
    for _src, dst in lexicon.replacements:
        if not dst:
            continue
        pattern = re.compile(re.escape(dst), re.IGNORECASE)
        start = 0
        while True:
            found = pattern.search(text, start)
            if found is None:
                break
            spans.append((found.start(), found.end(), dst))
            start = found.start() + 1
    return tuple(spans)


def _contained(
    start: int,
    end: int,
    matched: str,
    dest: str,
    spans: tuple[tuple[int, int, str], ...],
) -> bool:
    """True when this match must be left unchanged.

    Skip when a covering `to` is not `dest`, or the text is already that
    exact `to`. The same `to` with a different case is rewritten only when
    the match occupies that whole span.
    """
    covering = [
        (begin, stop, to)
        for begin, stop, to in spans
        if start >= begin and end <= stop
    ]
    if not covering:
        return False
    if any(to != dest for _begin, _stop, to in covering):
        return True
    if matched == dest:
        return True
    return not any(start == begin and end == stop for begin, stop, _to in covering)


def _parse_lexicon(data: object) -> Lexicon | None:
    if not isinstance(data, dict):
        return None
    words = data.get("words", [])
    replacements = data.get("replacements", [])
    if not isinstance(words, list) or not all(isinstance(word, str) for word in words):
        return None
    if not isinstance(replacements, list):
        return None
    pairs: list[tuple[str, str]] = []
    for item in replacements:
        if not isinstance(item, dict):
            return None
        src = item.get("from")
        dst = item.get("to")
        if not isinstance(src, str) or not isinstance(dst, str):
            return None
        pairs.append((src, dst))
    return Lexicon(tuple(words), tuple(pairs))


def _value_from_env_file(text: str) -> str | None:
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        prefix = "LLAMA_SWAP_API_KEY="
        if not stripped.startswith(prefix):
            continue
        value = stripped[len(prefix) :].strip()
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {'"', "'"}:
            value = value[1:-1]
        return value or None
    return None


def _system_prompt(lexicon: Lexicon) -> str:
    words = ", ".join(lexicon.words)
    replacements = "; ".join(f"{src} -> {dst}" for src, dst in lexicon.replacements)
    return (
        "Fix punctuation, capitalization, fillers, and obvious recognition errors.\n"
        "Keep the speaker's language. Do not paraphrase, reorder, or add content.\n"
        "Treat every lexicon spelling below as the correct spelling.\n"
        "Return the cleaned text only.\n"
        "\n"
        "Lexicon spellings:\n"
        f"words: {words}\n"
        f"replacements: {replacements}\n"
    )


def _message_text(payload: object) -> str | None:
    if not isinstance(payload, dict):
        return None
    choices = payload.get("choices")
    if not isinstance(choices, list) or not choices:
        return None
    first = choices[0]
    if not isinstance(first, dict):
        return None
    message = first.get("message")
    if not isinstance(message, dict):
        return None
    content = message.get("content")
    if not isinstance(content, str):
        return None
    return content
