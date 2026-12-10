#!/usr/bin/env bash
# Self-check of the ai-gaming state logic with a stub systemctl (no systemd needed).
set -euo pipefail
ROOT="$(cd -- "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export XDG_RUNTIME_DIR="$tmp" AI_GAMING_UNITS="a.service b.service"
mkdir "$tmp/bin"
printf '#!/usr/bin/env bash\necho "$*" >>"%s/calls"\n' "$tmp" >"$tmp/bin/systemctl"
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
run() { : >"$tmp/calls"; bash -euo pipefail "$ROOT/ai-gaming.sh" "$@" >/dev/null; }
calls() { cat "$tmp/calls"; }
state() { cat "$tmp/ai-gaming.state" 2>/dev/null || echo none; }
check() { [[ "$1" == "$2" ]] || { echo "FAIL: $3: got '$1' want '$2'"; exit 1; }; }

run on --auto;  check "$(state)" auto "auto on writes auto"; check "$(calls)" "stop a.service b.service" "auto on stops"
run off --auto; check "$(state)" none "auto off clears";     check "$(calls)" "start a.service b.service" "auto off restores auto"
run on;         check "$(state)" manual "manual on"
run on --auto;  check "$(state)" manual "auto on keeps manual"
run off --auto; check "$(state)" manual "auto off keeps manual"; check "$(calls)" "" "auto off does not start after manual"
run off;        check "$(state)" none "manual off clears";   check "$(calls)" "start a.service b.service" "manual off starts"
run off --auto; check "$(calls)" "" "auto off when off is a no-op"
run status;     check "$(calls)" "is-active a.service
is-active b.service" "status queries units"
if run bogus 2>/dev/null; then echo "FAIL: bogus accepted"; exit 1; fi
echo "ai-gaming self-check: OK"
