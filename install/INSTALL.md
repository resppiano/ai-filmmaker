# Install Guide — Agent One & Agent Two Film System

Plain-English setup. If you can copy files and paste three lines into one file,
you can do this. There's an install script that does most of it.

---

## The 30-second mental model

- **Same code on both machines.** All 15 Python modules are identical on Agent
  One and Agent Two. Only **one file differs** — `model_registry.yaml` — and the
  install script picks the right one for you.
- **Agent One = 7900 box** (heavy video renders locally).
  **Agent Two = 3060 box** (heavy video goes to RunPod; stills stay local).
- This installs ON TOP OF your existing `agent_one` package (your
  `mcp_server.py` + `agents/`). It doesn't replace those.

---

## What you need to provide (external resources)

Good news: to **start**, you need almost nothing new — most generators run in
"handoff" mode (you run them in their website and drop the files back).

| Thing | Needed? | Where it goes |
|---|---|---|
| **OpenRouter API key** (Hermes / Kimi) | Yes — you already have it | Hermes config (not here) |
| **RunPod API key** (Agent Two video) | Yes, Agent Two only — you already use RunPod | your base RunPod manager |
| ComfyUI running on the box | Yes (your existing setup) | local, no key |
| Higgsfield / Martini / Seedance / Nano Banana | **No key to start** — handoff mode | run in their website |
| Kling / HeyGen API keys | Optional, later | only if you flip them to `mode: api` |
| Python 3.10+ and PyYAML | Yes | script installs PyYAML |

You do **not** need to buy or wire up a pile of APIs to begin. Local + handoff
covers everything; add paid APIs later only if you want full automation.

---

## File map (what goes where)

| File | Agent One | Agent Two |
|---|---|---|
| 15 Python modules (`brain.py`, `router.py`, … `phases.py`) | ✅ identical | ✅ identical |
| `model_registry.yaml` | local-WAN version | RunPod version |

The script handles both — you never hand-pick files.

---

## Step 1 — Run the install script (on each machine)

Copy the whole install folder to the machine, then:

**On Agent One (7900 box):**
```bash
chmod +x install_agent.sh
./install_agent.sh --machine one \
  --dest  /path/to/your/agent_one \
  --brain /path/to/agent_one_brain
```

**On Agent Two (3060 box):**
```bash
./install_agent.sh --machine two \
  --dest  /path/to/your/agent_two \
  --brain /path/to/agent_two_brain
```

`--dest` is the folder that already has your `mcp_server.py`. `--brain` is a NEW
folder for that machine's project memory (keep them separate per machine). The
script copies the modules, installs the right registry, makes the brain folder,
writes `agent_env.sh`, and runs a self-check.

> Don't have an `agent_two` package yet? Run the Phase 0 `fork_agent_two.sh`
> first to create it from `agent_one`, then run this installer with `--machine two`.

---

## Step 2 — Wire `mcp_server.py` (the one manual edit, 3 lines)

Open `mcp_server.py` in the dest folder and add:

**(a) near the top, with the other imports:**
```python
from phases import all_phase_tools, ALL_PHASE_NAMES, handle_phase_tool
```

**(b) in your `list_tools()` — add `+ all_phase_tools()` to what it returns:**
```python
return [ ...your existing base tools... ] + all_phase_tools()
```

**(c) in your `call_tool()` — add this near the top:**
```python
if name in ALL_PHASE_NAMES:
    return [TextContent(type="text", text=handle_phase_tool(name, arguments))]
```

**(d) one removal — delete your OLD base `add_rule` tool** (both its entry in
`list_tools()` and its handler). The new typed `add_rule` replaces it; leaving
both registered breaks the server.

Do this on **both** machines (the file is the same).

---

## Step 3 — Set the brain folder before launching

Each time you start the server on a machine:
```bash
source /path/to/your/agent_one/agent_env.sh   # (or agent_two)
```
This points the server at that machine's brain folder. (You can also paste the
`export AGENT_ONE_BRAIN_DIR=...` line into however you normally launch it.)

---

## Step 4 — Register both servers with Hermes

Use `hermes_servers.mcp.json` as a template. It registers **both** servers so
Hermes can drive either or both. Fill in the real paths and brain folders:

```json
"agent_one": { "command": "python", "args": ["/path/to/agent_one/mcp_server.py"],
               "env": { "AGENT_ONE_BRAIN_DIR": "/path/to/agent_one_brain" } },
"agent_two": { "command": "python", "args": ["/path/to/agent_two/mcp_server.py"],
               "env": { "AGENT_ONE_BRAIN_DIR": "/path/to/agent_two_brain" } }
```

(`AGENT_ONE_BRAIN_DIR` is just the folder key both packages read — point each at
its own folder.)

---

## Step 5 — Smoke test

From Hermes:
```
agent_one.list_models     → lists the backends (comfyui_wan, ltx_video, ... seedance)
agent_one.start_project   → opens a project
agent_one.get_brain       → shows the (empty) brain
agent_two.list_models     → lists runpod_wan instead of comfyui_wan
```
If those respond, you're live.

---

## What works immediately vs. what needs one more step

**Works the moment Steps 1–5 are done** (no rendering wired yet): the whole
*brain* — projects, treatments, visual language, knowledge bank, series bible,
rules, reviews, shot tracking, edit/rerender bookkeeping, scenes, and
`route_preview` (shows which model WOULD render each shot). Handoff backends also
work: Hermes hands you a spec, you render in the tool, drop the file back.

**Needs the Director hookup** (to auto-render through APIs): in your Director,
register your render functions once —
```python
import dispatch
dispatch.register_renderer("comfyui_wan",   your_comfyui_video_fn)   # Agent One
dispatch.register_renderer("runpod_wan",    your_runpod_fn)          # Agent Two
dispatch.register_renderer("comfyui_image", your_image_fn)
```
— and have it call `dispatch.render_shot(shot, project)` instead of a hard-coded
generator. Until then, everything routes correctly but real renders come back as
handoff specs you run yourself. (See `PHASE2_INTEGRATION.md`.)

**Optional power-ups** (any time): a vision checker and auto-fixer for Phase 4
(see `PHASE4_INTEGRATION.md`), and flipping any handoff backend to `mode: api`
once you wire its renderer.

---

## If something doesn't work

- `list_models` errors → PyYAML missing: `python3 -m pip install pyyaml`.
- "duplicate tool name" → you didn't remove the old base `add_rule` (Step 2d).
- Tools run but brain files appear in the wrong place → `agent_env.sh` not
  sourced, or both machines point at the same brain folder. Give each its own.
- A backend you expected isn't listed → it's `enabled: false` in
  `model_registry.yaml`; flip it to `true`.

That's it. The two machines share everything except one registry file, and the
brain keeps each project consistent across both.
