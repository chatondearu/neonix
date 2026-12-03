#!/usr/bin/env bash
# Clipboard seam: save, paste once, restore — including an empty prior clipboard.
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")" && pwd)"
export XDG_RUNTIME_DIR="${TMPDIR:-/tmp}/dictation-ptt-paste-$$"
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

CLIP="$XDG_RUNTIME_DIR/clipboard.txt"
COPYLOG="$XDG_RUNTIME_DIR/wl-copy.log"
cat >"$XDG_RUNTIME_DIR/bin/wl-copy" <<EOF
#!/usr/bin/env bash
data=\$(cat)
printf '%s' "\$data" >"$CLIP"
printf '%s\n' "\$data" >>"$COPYLOG"
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wl-copy"

cat >"$XDG_RUNTIME_DIR/bin/wl-paste" <<EOF
#!/usr/bin/env bash
if [[ ! -s "$CLIP" ]]; then
  exit 1
fi
cat "$CLIP"
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wl-paste"

cat >"$XDG_RUNTIME_DIR/bin/wtype" <<'EOF'
#!/usr/bin/env bash
echo "WTYPE:$*" >>"${XDG_RUNTIME_DIR}/wtype.log"
exit 0
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wtype"

cat >"$XDG_RUNTIME_DIR/bin/python3" <<'EOF'
#!/usr/bin/env bash
echo "bonjour tout le monde"
exit 0
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/python3"

run_session() {
  rm -f "$COPYLOG" "$XDG_RUNTIME_DIR/wtype.log" "$XDG_RUNTIME_DIR/notify.log"
  : >"$COPYLOG"
  : >"$XDG_RUNTIME_DIR/wtype.log"
  "$ROOT/dictation-ptt.sh" start
  "$ROOT/dictation-ptt.sh" status | head -1 | grep -qx listening
  test "$(wc -l <"$COPYLOG")" -eq 0
  test "$(wc -l <"$XDG_RUNTIME_DIR/wtype.log")" -eq 0
  "$ROOT/dictation-ptt.sh" stop
  "$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle
  test "$(wc -l <"$XDG_RUNTIME_DIR/wtype.log")" -eq 1
  grep -q -- "-M ctrl -M shift v" "$XDG_RUNTIME_DIR/wtype.log"
  test ! -f "$XDG_RUNTIME_DIR/notify.log"
}

printf 'ancien' >"$CLIP"
run_session
mapfile -t copies <"$COPYLOG"
test "${copies[0]}" = "bonjour tout le monde"
test "${copies[1]}" = "ancien"
test "$(wc -l <"$COPYLOG")" -eq 2
test "$(cat "$CLIP")" = "ancien"

: >"$CLIP"
run_session
mapfile -t copies <"$COPYLOG"
test "${copies[0]}" = "bonjour tout le monde"
test "${copies[1]}" = ""
test "$(wc -l <"$COPYLOG")" -eq 2
test ! -s "$CLIP"

# wtype failure still restores the clipboard and notifies.
cat >"$XDG_RUNTIME_DIR/bin/wtype" <<'EOF'
#!/usr/bin/env bash
echo "WTYPE:$*" >>"${XDG_RUNTIME_DIR}/wtype.log"
exit 1
EOF
chmod +x "$XDG_RUNTIME_DIR/bin/wtype"
printf 'ancien' >"$CLIP"
rm -f "$COPYLOG" "$XDG_RUNTIME_DIR/notify.log"
"$ROOT/dictation-ptt.sh" start
set +e
"$ROOT/dictation-ptt.sh" stop
stop_rc=$?
set -e
test "$stop_rc" -ne 0
grep -q "wtype" "$XDG_RUNTIME_DIR/notify.log"
mapfile -t copies <"$COPYLOG"
test "${copies[0]}" = "bonjour tout le monde"
test "${copies[1]}" = "ancien"
test "$(cat "$CLIP")" = "ancien"
"$ROOT/dictation-ptt.sh" status | head -1 | grep -qx idle

echo OK
