#!/usr/bin/env bash
# auto/stream/whisper send the captured wav to whisper.cpp and never exec whisper-stream.
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")" && pwd)"
export XDG_RUNTIME_DIR="${TMPDIR:-/tmp}/dictation-ptt-stream-$$"
export XDG_CONFIG_HOME="$XDG_RUNTIME_DIR/config"
export DICTATION_DATA_DIR="$XDG_RUNTIME_DIR/data"
export DICTATION_STT=auto
mkdir -p "$XDG_RUNTIME_DIR/bin" "$DICTATION_DATA_DIR" "$XDG_CONFIG_HOME/dictation-ptt"
export PATH="$XDG_RUNTIME_DIR/bin:$PATH"

cat >"$XDG_CONFIG_HOME/dictation-ptt/config.json" <<'EOF'
{"silence_enabled": false, "max_duration_enabled": false}
EOF

cat >"$XDG_RUNTIME_DIR/bin/notify-send" <<'EOF'
#!/usr/bin/env bash
echo "NOTIFY:$*" >>"${XDG_RUNTIME_DIR}/notify.log"
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/notify-send"

cat >"$XDG_RUNTIME_DIR/bin/pw-record" <<'EOF'
#!/usr/bin/env bash
out="${@: -1}"
printf 'RIFF' >"$out"
sleep 60
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/pw-record"

cat >"$XDG_RUNTIME_DIR/bin/whisper-stream" <<'EOF'
#!/usr/bin/env bash
echo ran >>"${XDG_RUNTIME_DIR}/stream-ran"
exit 99
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/whisper-stream"

cat >"$XDG_RUNTIME_DIR/bin/wl-copy" <<'EOF'
#!/usr/bin/env bash
cat >/dev/null
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wl-copy"

cat >"$XDG_RUNTIME_DIR/bin/wl-paste" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wl-paste"

cat >"$XDG_RUNTIME_DIR/bin/wtype" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wtype"

cat >"$XDG_RUNTIME_DIR/bin/python3" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >>"${XDG_RUNTIME_DIR}/py.log"
wav="${@: -1}"
case "${DICTATION_PY_MODE:-ok}" in
  ok)
    [[ -s "$wav" ]] || { echo "wav missing" >&2; exit 1; }
    echo "bonjour tout le monde"
    exit 0
    ;;
  fail)
    echo "transcription failed: down" >&2
    exit 1
    ;;
  empty)
    echo "empty transcript" >&2
    exit 2
    ;;
esac
echo "bad mode" >&2
exit 1
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/python3"

STATE_DIR="$XDG_RUNTIME_DIR/dictation-ptt"
PYLOG="$XDG_RUNTIME_DIR/py.log"

assert_no_stream() {
  test ! -f "$XDG_RUNTIME_DIR/stream-ran"
  test ! -f "$STATE_DIR/stream.pid"
}

run_ok() {
  local mode="$1"
  export DICTATION_STT="$mode"
  export DICTATION_PY_MODE=ok
  rm -f "$PYLOG" "$XDG_RUNTIME_DIR/notify.log" "$XDG_RUNTIME_DIR/stream-ran"
  "$ROOT/dictation-ptt.sh" start
  "$ROOT/dictation-ptt.sh" status | head -1 | grep -qx listening
  assert_no_stream
  test ! -f "$PYLOG"
  "$ROOT/dictation-ptt.sh" stop
  "$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle
  assert_no_stream
  grep -q "whisper_cpp_transcribe.py" "$PYLOG"
  grep -q "$DICTATION_DATA_DIR/capture.wav" "$PYLOG"
  grep -q -- "--base-url http://127.0.0.1:10311" "$PYLOG"
  test ! -f "$XDG_RUNTIME_DIR/notify.log"
}

run_ok auto
run_ok stream
run_ok whisper

export DICTATION_STT=parakeet
export DICTATION_PY_MODE=ok
rm -f "$PYLOG" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" start
set +e
"$ROOT/dictation-ptt.sh" stop
stop_rc=$?
set -e
test "$stop_rc" -ne 0
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle
grep -q "invalide" "$XDG_RUNTIME_DIR/notify.log"
grep -q "critical" "$XDG_RUNTIME_DIR/notify.log"
test ! -f "$PYLOG"
assert_no_stream

export DICTATION_STT=auto
export DICTATION_PY_MODE=fail
rm -f "$PYLOG" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" start
set +e
"$ROOT/dictation-ptt.sh" stop
stop_rc=$?
set -e
test "$stop_rc" -ne 0
grep -q "transcription failed" "$XDG_RUNTIME_DIR/notify.log"
grep -q "critical" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle

export DICTATION_PY_MODE=empty
rm -f "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" start
"$ROOT/dictation-ptt.sh" stop
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle
test ! -f "$XDG_RUNTIME_DIR/notify.log"

# Host binaries would mask a removed stub. This PATH has only what the script needs.
HOST_BIN="$(dirname "$(command -v bash)")"
ORIG_PATH="$PATH"
iso_path() {
  local drop="$1" b f
  local iso="$XDG_RUNTIME_DIR/iso"
  export PATH="$ORIG_PATH"
  rm -rf "$iso"
  mkdir -p "$iso"
  for b in bash flock df awk pgrep date stat mkdir rm sleep cat tr dirname grep head jq; do
    ln -sf "$HOST_BIN/$b" "$iso/$b"
  done
  for f in notify-send pw-record wl-copy wl-paste wtype python3; do
    [[ "$f" == "$drop" ]] && continue
    ln -sf "$XDG_RUNTIME_DIR/bin/$f" "$iso/$f"
  done
  export PATH="$iso"
}

iso_path pw-record
rm -f "$XDG_RUNTIME_DIR/notify.log"
set +e
"$ROOT/dictation-ptt.sh" start
start_rc=$?
set -e
test "$start_rc" -ne 0
grep -q "pw-record" "$XDG_RUNTIME_DIR/notify.log"
grep -q "critical" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle

iso_path wtype
export DICTATION_PY_MODE=ok
rm -f "$PYLOG" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" start
set +e
"$ROOT/dictation-ptt.sh" stop
stop_rc=$?
set -e
test "$stop_rc" -ne 0
grep -q "wtype" "$XDG_RUNTIME_DIR/notify.log"
grep -q "critical" "$XDG_RUNTIME_DIR/notify.log"
test ! -f "$PYLOG"
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle

echo OK
