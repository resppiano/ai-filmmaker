# Phase 0 — Fork & Stand Up Agent Two

This creates the Agent Two film system on your 3060 box by forking your existing
`agent_one`, then making the three changes that distinguish it: RunPod-backed
video, a separate brain, and a second Hermes registration. Your `agent_one` is
not modified.

## What's in this overlay

| File | Purpose |
|---|---|
| `fork_agent_two.sh` | Copies agent_one → agent_two, overlays the registry, makes a brain dir |
| `model_registry.agent_two.yaml` | The 3060-tuned registry (heavy video → RunPod) |
| `hermes_agent_two.mcp.json` | Template to register both servers with Hermes |

## Prerequisite

Your `agent_one` package already contains the Phase 1 + Phase 2 files (`brain.py`,
`phase1_tools.py`, `router.py`, `dispatch.py`, `phase2_tools.py`) wired into
`mcp_server.py`. The fork carries all of that over automatically.

---

## Step 1 — Run the fork

Put `fork_agent_two.sh` and `model_registry.agent_two.yaml` in the same folder, then:

```bash
chmod +x fork_agent_two.sh
./fork_agent_two.sh /path/to/agent_one /path/to/agent_two /path/to/agent_two_brain
```

It copies the package (excluding caches, `.git`, and any brain data), installs
the Agent Two registry as `agent_two/model_registry.yaml`, and creates a
separate brain directory. Seven of the eight files are byte-for-byte identical
to Agent One — only `model_registry.yaml` differs.

---

## Step 2 — Point WAN at RunPod

The Agent Two registry replaces local `comfyui_wan` with a cloud `runpod_wan`
entry (the 3060 can't host heavy WAN while it's the assistant brain). In
`agent_two`'s Director startup, register your RunPod render function under that
name, and keep the local ones:

```python
import dispatch
dispatch.register_renderer("runpod_wan",    your_runpod_wan_render)   # heavy video → cloud
dispatch.register_renderer("comfyui_image", your_comfyui_image_render) # stills, local 3060
dispatch.register_renderer("ltx_video",     your_ltx_render)           # light drafts, local
```

`your_runpod_wan_render` is just your existing RunPod pod-up → render → pull flow
wrapped as `fn(shot, decision) -> output_path`. Higgsfield/Martini stay handoff.

Verified routing on this registry (router unchanged):
- draft b-roll → `ltx_video` (local) · keyframe → `comfyui_image` (local)
- hero action → `runpod_wan` (cloud) · hero cinematic → `higgsfield`/`martini` (online)
- under `tier=local`, RunPod is excluded and only the local pair is used.

---

## Step 3 — Let local image render coexist with the assistant model

The 3060 holds your always-on Gemma E4B (~9.6 GB). When Agent Two renders an
image locally, give ComfyUI room. Two options (this is open decision #2 in the
roadmap):

- **Time-slice (simplest):** unload the assistant model around a local render —
  `ollama stop <model>` or launch Ollama with `OLLAMA_KEEP_ALIVE=0` so it frees
  VRAM when idle, then it reloads on the next assistant call.
- **All-cloud video:** if you'd rather never contend, set Agent Two's render
  tier to push everything but stills outward — keep `comfyui_image` local and let
  video go to RunPod/online. (`set_render_tier` per project.)

For most work the time-slice is fine, because stills are quick and you're rarely
chatting and rendering in the same instant.

---

## Step 4 — Register Agent Two with Hermes

Use `hermes_agent_two.mcp.json` as the template. Register **both** servers so
Hermes can drive either, or both in parallel. The only per-system difference is
the path and the brain-dir env:

```json
"agent_two": {
  "command": "python",
  "args": ["/path/to/agent_two/mcp_server.py"],
  "env": { "AGENT_ONE_BRAIN_DIR": "/path/to/agent_two_brain" }
}
```

Note: `AGENT_ONE_BRAIN_DIR` is just the directory key both packages read — it's
historical naming, not a coupling. Pointing it at a separate folder is what keeps
Agent One's and Agent Two's projects from colliding.

---

## Step 5 — Smoke test from Hermes

```
agent_two.list_models          → shows runpod_wan / ltx_video / comfyui_image / higgsfield / martini
agent_two.start_project        → opens a project in the agent_two brain
agent_two.route_preview ...     → confirms heavy shots route to runpod_wan
agent_two.make_film ...         → end-to-end (cloud/online-rendered)
```

Milestone reached when `agent_two.make_film(...)` returns a result and the brain
file lands in the agent_two brain dir (not agent_one's).

---

## Recap — what differs vs. what's shared

**Differs (3 things):** the registry (`runpod_wan` instead of local `comfyui_wan`),
the brain directory (separate folder via env), and the renderer you register for
heavy video (RunPod instead of local ComfyUI).

**Identical (everything else):** `brain.py`, `phase1_tools.py`, `router.py`,
`dispatch.py`, `phase2_tools.py`, and your `mcp_server.py` / agents / `world.py`.
Same Hermes on top, commanding both.

That's the whole reason a second system is cheap: it's your proven Agent One with
a different registry and its own memory, running on the other box.
