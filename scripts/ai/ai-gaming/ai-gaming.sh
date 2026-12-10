# ai-gaming: stop local AI GPU services (llama-swap, whisper) to free VRAM for games.
# Sourced into a writeShellApplication; AI_GAMING_UNITS is set by dev/ai-gaming.nix.
# The state file records who turned it on (manual|auto) so a GameMode end hook
# (off --auto) never undoes a manual `on`.
read -r -a units <<<"${AI_GAMING_UNITS:?AI_GAMING_UNITS unset}"
state="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/ai-gaming.state"

usage() {
  echo "usage: ai-gaming on|off [--auto] | status" >&2
  exit 2
}

vram() {
  if command -v nvidia-smi >/dev/null; then
    echo "VRAM used: $(nvidia-smi --query-gpu=memory.used,memory.total --format=csv,noheader)"
  fi
}

current() { cat "$state" 2>/dev/null || true; }

cmd="${1:-}"
src=manual
case "${2:-}" in
  "") ;;
  --auto) src=auto ;;
  *) usage ;;
esac

case "$cmd" in
  on)
    # A manual on wins over an auto on; never downgrade manual to auto.
    if [[ "$(current)" != manual ]]; then echo "$src" >"$state"; fi
    systemctl stop "${units[@]}"
    echo "ai-gaming on ($(current)): stopped ${units[*]}"
    vram
    ;;
  off)
    prev="$(current)"
    if [[ "$src" == auto && "$prev" != auto ]]; then
      echo "ai-gaming off --auto: skipped (state: ${prev:-off})"
      exit 0
    fi
    systemctl start "${units[@]}"
    rm -f "$state"
    echo "ai-gaming off: started ${units[*]}"
    ;;
  status)
    for u in "${units[@]}"; do
      echo "$u: $(systemctl is-active "$u" || true)"
    done
    s="$(current)"
    echo "state: ${s:-off}"
    vram
    ;;
  *) usage ;;
esac
