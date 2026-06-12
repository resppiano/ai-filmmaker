# Phase 2 — Integration Guide (Model Router)

Four new files. Same two-edit wiring into `mcp_server.py` as Phase 1, plus one
change in the Director: stop hard-coding Kling, call the router instead.

---

## 1. Drop the files in

```
agentone/
  model_registry.yaml   ← NEW (the backends + their strengths/costs)
  router.py             ← NEW (scores a shot → picks a backend)
  dispatch.py           ← NEW (runs it: api render OR handoff packet)
  phase2_tools.py       ← NEW (3 MCP tools)
  mcp_server.py         ← edit (same 2 splices)
  brain.py, phase1_tools.py, world.py, agents/...  ← unchanged
```

`router.py` reads `model_registry.yaml` if PyYAML is installed; otherwise it
falls back to an identical embedded default, so it always runs. No new hard deps.

---

## 2. Two edits to `mcp_server.py` (extends Phase 1)

```python
from phase2_tools import phase2_tools, handle_phase2, PHASE2_NAMES   # + this
```

```python
@self.server.list_tools()
async def list_tools():
    return [...your 9...] + phase1_tools() + phase2_tools()          # + phase2_tools()
```

```python
@self.server.call_tool()
async def call_tool(name, arguments):
    if name in PHASE1_NAMES:
        return [TextContent(type="text", text=handle_phase1(name, arguments))]
    if name in PHASE2_NAMES:                                          # + this block
        return [TextContent(type="text", text=handle_phase2(name, arguments))]
    # ...existing...
```

New tools Hermes gains: `set_render_tier`, `route_preview`, `list_models`.

---

## 3. The Director change (the heart of Phase 2)

**Before** (hard-coded): the Director builds a Kling prompt and calls the Kling
tool for every shot.

**After**: the Director builds the shot, then lets the router choose the backend
and `dispatch` run it.

### 3a. Register your existing renderers once, at startup

A renderer is any callable `fn(shot: dict, decision: dict) -> result`. Point each
at the render code you already have:

```python
import dispatch
dispatch.register_renderer("comfyui_wan",   my_comfyui_video_render)   # existing fn
dispatch.register_renderer("comfyui_image", my_comfyui_image_render)   # existing fn
dispatch.register_renderer("ltx_video",     my_ltx_render)             # if you have it
# dispatch.register_renderer("kling", my_kling_render)  # if you re-enable kling
```

Backends you DON'T register (higgsfield, martini) automatically fall through to a
**handoff packet** — no error.

### 3b. Replace the per-shot render call

```python
import dispatch

for shot in shots:
    # shot is your normal creative dict; add the router-signal fields below
    result = dispatch.render_shot(shot, project=project_name)

    if result["status"] == "rendered":
        save(result["result"])                     # your file path
    elif result["status"] == "handoff":
        notify_hermes(result)                      # show the spec; you render it
    elif result["status"] == "blocked":
        notify_hermes(result["suggestion"])        # e.g. "enable heygen"
```

### 3c. Shot fields the router reads

Add whichever apply to each shot dict (all optional, sane defaults). Unknown
fields are ignored, so this won't disturb your existing shot structure:

| field | values | drives |
|---|---|---|
| `subject` | talking_head / action / establishing / broll / still | tag match |
| `needs_lipsync` | true/false | forces a lip-sync–capable backend |
| `motion` | low / medium / high | high → action tools |
| `style` | photoreal / stylized / animated | tag match |
| `camera_move` | static / simple / cinematic | cinematic → Higgsfield/Martini |
| `duration_seconds` | number | excludes backends that can't reach it |
| `fidelity` | draft / hero | draft → local/cheap, hero → best |
| `still` | true/false | true → image generator |
| `frame_control_required` | true/false | continuity shots → frame-control backends |

You don't have to set all of them — even `{"fidelity":"draft"}` routes sensibly.

---

## 4. How the router decides (so the picks make sense)

- **Hard filters** drop anything that *can't* do the shot: wrong media, clip too
  long, no frame control when required, no lip-sync when required, over budget,
  or non-local under `tier=local`.
- **Soft score** = strength-tag overlap, a dedicated-lip-sync bonus, a hero bonus,
  a local-first nudge under `auto`, minus cost.
- **Tiers:** `local` = free only; `online` = prefer cloud; `auto` (default) =
  local-first, escalate when a shot genuinely needs it.
- **Budget** (optional, relative units): skips online backends whose
  `cost_per_second × duration` would exceed it. Leave a budget alone by omitting
  it; clear it by passing budget = null.

Use `route_preview` to see the pick + reasoning before spending, and
`list_models` to see what's enabled.

---

## 5. Enabling Kling / HeyGen / OmniHuman

They're in `model_registry.yaml` as `enabled: false`. Flip to `true` to let the
router use them (and register a renderer for the `api` ones). HeyGen/OmniHuman
give you real lip-sync, so talking-head shots will prefer them over Martini.

---

## 6. Agent Two variant (one edit)

Agent Two's 3060 can't do heavy local video. In its copy of
`model_registry.yaml`:

- `comfyui_wan` → set `tier: cloud`, `mode: api`, and rename/point it at your
  **RunPod** WAN renderer (register that renderer under the same name), OR set
  `enabled: false` and add a `runpod_wan` entry with `tier: cloud`.
- Keep `comfyui_image` and `ltx_video` local (light).
- Higgsfield/Martini unchanged.

Result: Agent Two keeps stills/keyframes local and pushes real video to
RunPod/online — exactly the §0 division of labor. No code change, just registry.

---

## 7. Quick self-test

```bash
python3 -c "import router as R; \
print(R.list_models_text()); \
print(R.route_preview_text({'fidelity':'hero','camera_move':'cinematic','duration_seconds':6}))"
```

You should see the enabled backends and a routed pick with reasoning.
