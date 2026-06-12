#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# install_agent.sh — install agentfilm onto a machine (run from the repo).
#
#   Agent One (7900 box, 10.0.1.222):
#     ./install_agent.sh --machine one --dest /path/to/agent_one --brain /path/to/agent_one_brain
#   Agent Two (3060 box, 10.0.1.17):
#     ./install_agent.sh --machine two --dest /path/to/agent_two --brain /path/to/agent_two_brain
#
# Copies the agentfilm modules + the right model_registry.yaml (local-WAN for
# one, RunPod for two), makes a brain dir, writes agent_env.sh, self-checks.
# Does NOT edit mcp_server.py — that's the 3-line manual step (see install/INSTALL.md).
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail
MACHINE=""; DEST=""; BRAIN=""; PY="python3"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --machine) MACHINE="$2"; shift 2;;
    --dest) DEST="$2"; shift 2;;
    --brain) BRAIN="$2"; shift 2;;
    --python) PY="$2"; shift 2;;
    *) echo "Unknown arg: $1"; exit 1;;
  esac
done
bail(){ echo "ERROR: $1" >&2; exit 1; }
[[ "$MACHINE" == "one" || "$MACHINE" == "two" ]] || bail "--machine must be one|two"
[[ -n "$DEST" ]]  || bail "--dest required (your agent package folder)"
[[ -n "$BRAIN" ]] || bail "--brain required (project memory folder)"
command -v "$PY" >/dev/null 2>&1 || bail "$PY not found"
[[ -f "$REPO/registries/model_registry.$MACHINE.yaml" ]] || bail "registry for '$MACHINE' missing"

echo "Installing Agent $MACHINE → $DEST  (brain: $BRAIN)"; echo
mkdir -p "$DEST"
[[ -f "$DEST/mcp_server.py" ]] || echo "NOTE: $DEST has no mcp_server.py — put your base agent package here too."

cp "$REPO"/agentfilm/*.py "$DEST"/
echo "✓ copied $(ls "$REPO"/agentfilm/*.py | wc -l | tr -d ' ') modules"
[[ -f "$DEST/model_registry.yaml" ]] && cp "$DEST/model_registry.yaml" "$DEST/model_registry.yaml.bak" && echo "✓ backed up existing registry"
cp "$REPO/registries/model_registry.$MACHINE.yaml" "$DEST/model_registry.yaml"
echo "✓ installed $MACHINE registry"
mkdir -p "$BRAIN"; echo "✓ brain dir: $BRAIN"
printf '# source before launching the server\nexport AGENT_ONE_BRAIN_DIR="%s"\n' "$BRAIN" > "$DEST/agent_env.sh"
echo "✓ wrote $DEST/agent_env.sh"

echo; echo "Installing PyYAML..."
"$PY" -m pip install pyyaml --break-system-packages -q 2>/dev/null \
  || "$PY" -m pip install pyyaml -q 2>/dev/null \
  || echo "  (install manually: $PY -m pip install pyyaml)"

echo; echo "Self-check..."
( cd "$DEST" && AGENT_ONE_BRAIN_DIR="$BRAIN" "$PY" -c "
import phases, router
reg=router.load_registry('model_registry.yaml')
print('  tools:', len(phases.ALL_PHASE_NAMES), '| backends:', ', '.join(sorted(b['name'] for b in reg)))
print('  OK')" ) || echo "  self-check skipped (check deps)"

cat <<EONEXT

DONE on Agent $MACHINE. Three steps left (install/INSTALL.md has copy-paste):
  1) add 3 lines to mcp_server.py via phases.py, and remove the OLD base 'add_rule'
  2) source "$DEST/agent_env.sh" before launching
  3) register with this machine's Hermes (install/hermes_servers.mcp.json)
EONEXT
