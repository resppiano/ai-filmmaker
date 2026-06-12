#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# fork_agent_two.sh — Phase 0: fork agent_one → agent_two (the 3060 film system)
#
# Copies your EXISTING agent_one package (mcp_server.py, agents/, world.py, the
# RunPod manager, plus the Phase 1/2 files) into a new agent_two/ package, then
# overlays the Agent Two registry (heavy video → RunPod) and creates a SEPARATE
# brain directory so the two systems' projects never collide.
#
# Nothing of your agent_one is modified.
#
# Usage:
#   ./fork_agent_two.sh [SRC_agent_one_dir] [DST_agent_two_dir] [agent_two_brain_dir]
#
# Defaults (edit to taste):
#   SRC   = $HOME/agent_one
#   DST   = $HOME/agent_two
#   BRAIN = $HOME/agent_two_brain
#
# Place model_registry.agent_two.yaml next to this script before running.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

SRC="${1:-$HOME/agent_one}"
DST="${2:-$HOME/agent_two}"
BRAIN="${3:-$HOME/agent_two_brain}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Fork plan:"
echo "  source (agent_one) : $SRC"
echo "  dest   (agent_two) : $DST"
echo "  brain dir          : $BRAIN"
echo

if [[ ! -d "$SRC" ]]; then
  echo "ERROR: source '$SRC' not found. Pass your agent_one path as arg 1." >&2
  exit 1
fi
if [[ -e "$DST" ]]; then
  echo "ERROR: dest '$DST' already exists. Remove it or choose another path." >&2
  exit 1
fi
if [[ ! -f "$HERE/model_registry.agent_two.yaml" ]]; then
  echo "ERROR: model_registry.agent_two.yaml not found next to this script." >&2
  exit 1
fi

# ── 1. copy the package, excluding caches, VCS, and any brain data ───────────
EXCLUDES=(--exclude='__pycache__' --exclude='*.pyc' --exclude='.git'
          --exclude='.venv' --exclude='agentone_brain' --exclude='*.brain.json'
          --exclude='_active.json' --exclude='_render.json')

mkdir -p "$DST"
if command -v rsync >/dev/null 2>&1; then
  rsync -a "${EXCLUDES[@]}" "$SRC"/ "$DST"/
else
  cp -a "$SRC"/. "$DST"/
  # best-effort prune if rsync absent
  find "$DST" -name '__pycache__' -type d -prune -exec rm -rf {} + 2>/dev/null || true
  rm -f "$DST"/agentone_brain/*.brain.json "$DST"/agentone_brain/_*.json 2>/dev/null || true
fi
echo "✓ copied agent_one → agent_two"

# ── 2. overlay the Agent Two (RunPod-tuned) registry ─────────────────────────
cp "$HERE/model_registry.agent_two.yaml" "$DST/model_registry.yaml"
echo "✓ installed Agent Two registry (heavy video → RunPod, stills/drafts local)"

# ── 3. separate brain directory ──────────────────────────────────────────────
mkdir -p "$BRAIN"
echo "✓ created separate brain dir: $BRAIN"

cat <<EONEXT

Done. agent_two is ready at: $DST

NEXT STEPS (see PHASE0_FORK.md for detail):
  1. In agent_two's Director startup, register your RunPod WAN renderer:
         dispatch.register_renderer("runpod_wan", your_runpod_render_fn)
     and keep your local image/LTX renderers registered too.
  2. Register agent_two as a SECOND MCP server in Hermes, with env:
         AGENT_ONE_BRAIN_DIR=$BRAIN
     (use hermes_agent_two.mcp.json as the template)
  3. Smoke test from Hermes:
         agent_two.list_models
         agent_two.start_project  (then route_preview / make_film)
EONEXT
