"""Lexicon text seam and llama-swap cleanup against a localhost stub."""

from __future__ import annotations

import json
import sys
import threading
import time
from contextlib import contextmanager
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import dictation_lexicon as lex
import whisper_cpp_transcribe as whisper


class _Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_POST(self) -> None:  # noqa: N802
        length = int(self.headers.get("Content-Length", "0"))
        body = self.rfile.read(length)
        server = self.server
        assert isinstance(server, _Stub)
        server.bodies.append(body)
        server.paths.append(self.path)
        server.types.append(self.headers.get("Content-Type", ""))
        server.auths.append(self.headers.get("Authorization"))
        # Logger stays free of the Authorization value.
        server.logs.append(f"POST {self.path}")
        if server.delay:
            time.sleep(server.delay)
        status, payload = server.reply
        raw = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(raw)))
        self.end_headers()
        self.wfile.write(raw)

    def log_message(self, fmt: str, *args: object) -> None:
        return


class _Stub(ThreadingHTTPServer):
    allow_reuse_address = True
    daemon_threads = True

    def __init__(self, reply: tuple[int, dict], delay: float = 0.0) -> None:
        super().__init__(("127.0.0.1", 0), _Handler)
        self.reply = reply
        self.delay = delay
        self.bodies: list[bytes] = []
        self.paths: list[str] = []
        self.types: list[str] = []
        self.auths: list[str | None] = []
        self.logs: list[str] = []


@contextmanager
def stub(reply: tuple[int, dict], delay: float = 0.0):
    httpd = _Stub(reply, delay)
    thread = threading.Thread(target=httpd.serve_forever, daemon=True)
    thread.start()
    try:
        yield httpd
    finally:
        httpd.shutdown()
        httpd.server_close()


def _lexicon() -> lex.Lexicon:
    return lex.Lexicon(
        words=("NixOS", "Graphify"),
        replacements=(("graph if a", "Graphify"), ("graphifa", "Graphify")),
    )


def test_missing_and_empty_lexicon_do_nothing(tmp_path: Path) -> None:
    missing = lex.load_lexicon(tmp_path / "missing.json")
    assert missing.invalid is False
    assert missing.lexicon == lex.Lexicon()
    assert lex.initial_prompt(missing.lexicon) is None
    assert lex.apply_replacements("voir graphifa", missing.lexicon) == "voir graphifa"

    path = tmp_path / "lexicon.json"
    path.write_text("{}\n", encoding="utf-8")
    empty = lex.load_lexicon(path)
    assert empty.invalid is False
    assert empty.lexicon == lex.Lexicon()


def test_invalid_json_is_ignored(tmp_path: Path) -> None:
    path = tmp_path / "lexicon.json"
    path.write_text("{not json", encoding="utf-8")
    loaded = lex.load_lexicon(path)
    assert loaded.invalid is True
    assert loaded.lexicon == lex.Lexicon()
    assert "not json" not in lex.INVALID_LEXICON_NOTICE

    path.write_text('{"words": "NixOS", "replacements": []}\n', encoding="utf-8")
    assert lex.load_lexicon(path).invalid is True


def test_load_words_and_replacements(tmp_path: Path) -> None:
    path = tmp_path / "lexicon.json"
    path.write_text(
        json.dumps(
            {
                "words": ["NixOS", "Graphify"],
                "replacements": [
                    {"from": "graphifa", "to": "Graphify"},
                    {"from": "graph if a", "to": "Graphify"},
                ],
            }
        ),
        encoding="utf-8",
    )
    loaded = lex.load_lexicon(path)
    assert loaded.invalid is False
    assert loaded.lexicon.words == ("NixOS", "Graphify")
    assert lex.initial_prompt(loaded.lexicon) == "NixOS, Graphify"


def test_replacements_are_whole_word_case_insensitive() -> None:
    item = lex.Lexicon(replacements=(("graphifa", "Graphify"),))
    assert lex.apply_replacements("voir GRAPHIFA ici", item) == "voir Graphify ici"
    assert lex.apply_replacements("graphifa.", item) == "Graphify."
    assert lex.apply_replacements("graphifax", item) == "graphifax"


def test_longer_phrase_is_not_split() -> None:
    item = lex.Lexicon(
        replacements=(("graph", "SHORT"), ("graph if a", "Graphify")),
    )
    assert lex.apply_replacements("see graph if a now", item) == "see Graphify now"
    assert lex.apply_replacements("see graph now", item) == "see SHORT now"


def test_replacement_target_is_not_rewritten() -> None:
    item = lex.Lexicon(replacements=(("aa bb", "xx aa"), ("aa", "ZZ")))
    assert lex.apply_replacements("aa bb", item) == "xx aa"


def test_lexicon_path(monkeypatch, tmp_path: Path) -> None:
    custom = tmp_path / "custom.json"
    monkeypatch.setenv("DICTATION_LEXICON", str(custom))
    assert lex.lexicon_path() == custom
    monkeypatch.delenv("DICTATION_LEXICON")
    monkeypatch.setenv("XDG_CONFIG_HOME", str(tmp_path))
    assert lex.lexicon_path() == tmp_path / "dictation-ptt" / "lexicon.json"


def test_api_key_env_wins_and_file_is_parsed(tmp_path: Path) -> None:
    # A directory read would raise; env must win without touching it.
    assert lex.load_api_key({"LLAMA_SWAP_API_KEY": "from-env"}, tmp_path) == "from-env"
    key_file = tmp_path / "llama-swap-api-key"
    key_file.write_text('# note\nLLAMA_SWAP_API_KEY="from-file"\n', encoding="utf-8")
    assert lex.load_api_key({}, key_file) == "from-file"
    assert lex.load_api_key({}, tmp_path / "missing") is None


def test_defaults_match_plan() -> None:
    assert lex.DEFAULT_LLM_URL == "http://127.0.0.1:9292/v1/chat/completions"
    assert lex.DEFAULT_LLM_MODEL == "nemotron-3.5-bolt:e4b-q4"
    assert lex.LLM_TIMEOUT_SECONDS == 20.0


def test_finish_second_pass_keeps_existing_to() -> None:
    item = lex.Lexicon(replacements=(("aa bb", "xx aa"), ("aa", "ZZ")))

    def punct(text: str, _lexicon: lex.Lexicon) -> str:
        return text + "."

    paste = lex.finish_transcript("aa bb", item, cleanup=punct)
    assert paste.text == "xx aa."
    assert paste.notices == ()

    def put_back(text: str, _lexicon: lex.Lexicon) -> str:
        return text + " aa."

    paste = lex.finish_transcript("aa bb", item, cleanup=put_back)
    assert paste.text == "xx aa ZZ."

    hyphen = lex.Lexicon(replacements=(("neo nix", "neo-nix"), ("neo", "Neo")))
    paste = lex.finish_transcript("use neo nix today", hyphen, cleanup=punct)
    assert paste.text == "use neo-nix today."

    # Cleanup capitalizes the first letter only. The `to` must still be kept.
    def capitalize_first(text: str, _lexicon: lex.Lexicon) -> str:
        return text[:1].upper() + text[1:] + "."

    paste = lex.finish_transcript("aa bb", item, cleanup=capitalize_first)
    assert paste.text == "Xx aa."
    assert paste.notices == ()

    # A shorter `to` inside a longer `from` must not block that `from`.
    phrase = lex.Lexicon(replacements=(("graph if a", "Graphify"), ("gif", "if")))

    def restore_long_from(_text: str, _lexicon: lex.Lexicon) -> str:
        return "graph if a."

    paste = lex.finish_transcript("graph if a", phrase, cleanup=restore_long_from)
    assert paste.text == "Graphify."
    assert paste.notices == ()

    # A `from` that sits inside its own longer `to` must not expand again.
    nested = lex.Lexicon(replacements=(("aa", "xx aa"),))
    paste = lex.finish_transcript("aa", nested, cleanup=punct)
    assert paste.text == "xx aa."
    assert paste.notices == ()


def test_finish_second_pass_rewrites_case_only_to() -> None:
    item = lex.Lexicon(replacements=(("nixos", "NixOS"),))

    def title_case(_text: str, _lexicon: lex.Lexicon) -> str:
        return "Nixos."

    paste = lex.finish_transcript("nixos", item, cleanup=title_case)
    assert paste.text == "NixOS."
    assert paste.notices == ()

    def lower(_text: str, _lexicon: lex.Lexicon) -> str:
        return "nixos."

    paste = lex.finish_transcript("nixos", item, cleanup=lower)
    assert paste.text == "NixOS."
    assert paste.notices == ()


def test_finish_pastes_cleaned_text_and_keeps_replacement() -> None:
    def cleanup(text: str, _lexicon: lex.Lexicon) -> str:
        assert text == "voir Graphify ici"
        return "voir graphifa ici."

    paste = lex.finish_transcript("voir graphifa ici", _lexicon(), cleanup=cleanup)
    assert paste.text == "voir Graphify ici."
    assert paste.notices == ()


def test_finish_on_cleanup_failure_pastes_replacement() -> None:
    def cleanup(_text: str, _item: lex.Lexicon) -> str | None:
        return None

    paste = lex.finish_transcript("voir graphifa", _lexicon(), cleanup=cleanup)
    assert paste.text == "voir Graphify"
    assert paste.notices == (lex.CLEANUP_NOTICE,)
    assert "Bearer" not in paste.notices[0]


def _cleanup(httpd: _Stub, secret: str, logs: list[str], timeout: float = 5.0) -> str | None:
    port = httpd.server_address[1]
    return lex.cleanup_transcript(
        "voir Graphify ici",
        _lexicon(),
        url=f"http://127.0.0.1:{port}/v1/chat/completions",
        model=lex.DEFAULT_LLM_MODEL,
        api_key=secret,
        timeout=timeout,
        log=logs.append,
    )


def test_cleanup_success_sends_text_and_spellings_not_audio() -> None:
    secret = "test-bearer-value"
    logs: list[str] = []
    payload = {"choices": [{"message": {"content": "Voir Graphify ici."}}]}
    with stub((200, payload)) as httpd:
        text = _cleanup(httpd, secret, logs)
    assert text == "Voir Graphify ici."
    assert httpd.paths == ["/v1/chat/completions"]
    assert httpd.auths == [f"Bearer {secret}"]
    assert httpd.types[0].startswith("application/json")
    body = json.loads(httpd.bodies[0])
    assert body["model"] == "nemotron-3.5-bolt:e4b-q4"
    assert "audio" not in body
    assert "file" not in body
    assert b"RIFF" not in httpd.bodies[0]
    assert body["messages"][1]["content"] == "voir Graphify ici"
    system = body["messages"][0]["content"]
    assert "do not paraphrase" in system.lower()
    assert "NixOS" in system
    assert "Graphify" in system
    assert "graphifa -> Graphify" in system
    assert secret not in "\n".join(logs)
    assert secret not in "\n".join(httpd.logs)
    assert "cleanup http 200" in logs


def test_cleanup_401_timeout_and_empty_paste_replacement(capsys) -> None:
    secret = "test-bearer-value"
    logs: list[str] = []
    with stub((401, {"error": secret})) as httpd:
        text = _cleanup(httpd, secret, logs)
    assert text is None
    assert "cleanup http 401" in logs
    assert secret not in "\n".join(logs)
    assert secret not in "\n".join(httpd.logs)
    assert httpd.auths == [f"Bearer {secret}"]
    captured = capsys.readouterr()
    assert secret not in captured.out
    assert secret not in captured.err

    logs = []
    started = time.monotonic()
    with stub((200, {"choices": [{"message": {"content": "late"}}]}), delay=1.0) as httpd:
        text = _cleanup(httpd, secret, logs, timeout=0.3)
        elapsed = time.monotonic() - started
    assert text is None
    assert elapsed < 0.9
    assert "cleanup timeout" in logs
    assert secret not in "\n".join(logs)

    logs = []
    with stub((200, {"choices": [{"message": {"content": "  "}}]})) as httpd:
        text = _cleanup(httpd, secret, logs)
    assert text is None
    assert "cleanup empty" in logs
    paste = lex.finish_transcript(
        "voir graphifa",
        _lexicon(),
        cleanup=lambda _text, _item: None,
    )
    assert paste.text == "voir Graphify"
    assert secret not in paste.text
    assert secret not in "".join(paste.notices)


def test_whisper_prompt_posts_words_and_omits_when_unset(tmp_path: Path) -> None:
    wav = tmp_path / "a.wav"
    wav.write_bytes(b"RIFFwav")
    with stub((200, {"text": "bonjour"})) as httpd:
        text = whisper.transcribe_file(
            wav,
            f"http://127.0.0.1:{httpd.server_address[1]}",
            prompt="NixOS, Graphify",
        )
        body = httpd.bodies[0]
    assert text == "bonjour"
    assert b'name="prompt"' in body
    assert b"NixOS, Graphify" in body

    with stub((200, {"text": "bonjour"})) as httpd:
        whisper.transcribe_file(wav, f"http://127.0.0.1:{httpd.server_address[1]}")
        assert b'name="prompt"' not in httpd.bodies[0]


def test_main_wires_prompt_cleanup_and_failure_paste(tmp_path: Path, monkeypatch, capsys) -> None:
    secret = "test-bearer-value"
    path = tmp_path / "lexicon.json"
    path.write_text(
        json.dumps(
            {
                "words": ["NixOS", "Graphify"],
                "replacements": [{"from": "graphifa", "to": "Graphify"}],
            }
        ),
        encoding="utf-8",
    )
    wav = tmp_path / "a.wav"
    wav.write_bytes(b"RIFF")
    monkeypatch.setenv("DICTATION_LEXICON", str(path))
    monkeypatch.setenv("LLAMA_SWAP_API_KEY", secret)
    monkeypatch.delenv("DICTATION_LLM_URL", raising=False)
    monkeypatch.delenv("DICTATION_LLM_MODEL", raising=False)
    monkeypatch.setattr(sys, "argv", ["whisper", str(wav), "--base-url", "http://127.0.0.1:10311"])
    notices: list[str] = []
    monkeypatch.setattr(whisper, "notify_critical", notices.append)
    seen: dict[str, object] = {}

    def fake_transcribe(wav_path: Path, base_url: str, **kwargs: object) -> str:
        seen["prompt"] = kwargs.get("prompt")
        seen["base_url"] = base_url
        return "voir graphifa"

    def fake_cleanup(text: str, _item: lex.Lexicon, **kwargs: object) -> str:
        seen["text"] = text
        seen["url"] = kwargs["url"]
        seen["model"] = kwargs["model"]
        seen["timeout"] = kwargs["timeout"]
        seen["api_key"] = kwargs["api_key"]
        return "Voir Graphify."

    monkeypatch.setattr(whisper, "transcribe_file", fake_transcribe)
    monkeypatch.setattr(whisper, "cleanup_transcript", fake_cleanup)
    assert whisper.main() == 0
    captured = capsys.readouterr()
    assert captured.out.strip() == "Voir Graphify."
    assert seen["prompt"] == "NixOS, Graphify"
    assert seen["text"] == "voir Graphify"
    assert seen["url"] == lex.DEFAULT_LLM_URL
    assert seen["model"] == lex.DEFAULT_LLM_MODEL
    assert seen["timeout"] == 20.0
    assert seen["api_key"] == secret
    assert notices == []
    assert secret not in captured.out
    assert secret not in captured.err

    def fail_cleanup(text: str, _item: lex.Lexicon, **kwargs: object) -> None:
        seen["failed_text"] = text
        return None

    monkeypatch.setattr(whisper, "cleanup_transcript", fail_cleanup)
    assert whisper.main() == 0
    captured = capsys.readouterr()
    assert captured.out.strip() == "voir Graphify"
    assert notices == [lex.CLEANUP_NOTICE]
    assert secret not in captured.out
    assert secret not in captured.err
    assert secret not in "".join(notices)


def test_main_invalid_lexicon_notifies_and_still_pastes(tmp_path: Path, monkeypatch, capsys) -> None:
    path = tmp_path / "lexicon.json"
    path.write_text("{", encoding="utf-8")
    wav = tmp_path / "a.wav"
    wav.write_bytes(b"RIFF")
    monkeypatch.setenv("DICTATION_LEXICON", str(path))
    monkeypatch.setattr(sys, "argv", ["whisper", str(wav), "--base-url", "http://127.0.0.1:10311"])
    notices: list[str] = []
    monkeypatch.setattr(whisper, "notify_critical", notices.append)
    # Do not read the real agenix file from this test.
    monkeypatch.setattr(whisper, "load_api_key", lambda: None)
    seen: dict[str, object] = {}

    def fake_transcribe(*_args: object, **kwargs: object) -> str:
        seen["prompt"] = kwargs.get("prompt")
        return "bonjour"

    monkeypatch.setattr(whisper, "transcribe_file", fake_transcribe)
    monkeypatch.setattr(
        whisper,
        "cleanup_transcript",
        lambda text, item, **kwargs: "Bonjour.",
    )
    assert whisper.main() == 0
    assert capsys.readouterr().out.strip() == "Bonjour."
    assert seen["prompt"] is None
    assert notices == [lex.INVALID_LEXICON_NOTICE]
