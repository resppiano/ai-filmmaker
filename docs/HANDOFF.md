# Agent One / Agent Two — Session Handoff

**Last updated:** 2026-06-12
**Owner:** Greg Jones (last name Jones — earlier "Fowler" was an error)
**Purpose of this file:** let a fresh session (Claude, another instance, or a
coding agent) resume this build cold, with no prior context.

---

## 1. What we're building

A self-hosted clone of **InVideo's "Agent One"** — a director-in-the-chair AI
filmmaking agent with a persistent project "brain," automatic per-shot model
selection, and surgical multi-shot editing — commanded by **Hermes** (Nous
Research agent running Kimi K2.6 via OpenRouter) over MCP.

Two parallel systems on Greg's two GPU boxes:
- **Agent One** — RX 7900 XTX / 24 GB / ROCm. The heavy production house; runs
  ComfyUI/WAN video locally.
- **Agent Two** — RTX 3060 / 12 GB / CUDA. Already the always-on assistant brain
  (Gemma E4B resident); a light, fast film system that pushes heavy video to
  RunPod + online tier and keeps stills/keyframes local.

Hermes sits on top of both and can drive either, or both in parallel.

---

## 2. Current status

| Phase | Scope | State |
|---|---|---|
| Roadmaps | Full InVideo-parity plan for both systems | ✅ written |
| Phase 1 | Treatment + Brain (persistent project memory) | ✅ built + tested |
| Phase 2 | Model router (auto per-shot backend selection) | ✅ built + tested |
| Phase 0 | Fork agent_one → agent_two (Agent Two stand-up) | ✅ built + tested |
| Phase 3 | Multi-shot editing (change one, re-render affected) | ✅ built + tested |
| Phase 4 | Review + rules hardening | ✅ built + tested |
| Phase 5 | Thin: variants + hero pick + scenes | ✅ built + tested |
| Enrichment | Brain style fields (avoid/primary_reference/film_stock) | ✅ built + tested |
| Harvest | filtersafe + prompt templates + Seedance/Nano Banana | ✅ built + tested |

**All phases built and tested.** Architecture decision locked: **two modes, one
shared core** — Agent One is autopilot; Tim Simmons / Theoretically Media's
pipeline stays a SEPARATE manual-mode skill (to be donated/installed on its own).
They share libraries (filtersafe, director_templates), the brain schema, and
folder conventions; they are NOT merged. Curation is a human act and lives in
manual mode — Phase 5 in autopilot is deliberately thin (generate options +
accept a hero pick). Remaining work is integration on Greg's side (§8).

All code was smoke-tested in isolation with mocked dependencies. **Wiring into
Greg's live `mcp_server.py` / Director is pending on his side** (the integration
guides tell him the exact splices; whether he's done them yet is unknown to this
session).

---

## 3. File inventory (all under /mnt/user-data/outputs/)

These are drop-ins for Greg's `agentone` package (and the forked `agent_two`).

**Roadmaps**
- `AGENT_ONE_ROADMAP.md` — InVideo-parity plan, Agent One
- `AGENT_TWO_ROADMAP.md` — same plan adapted to the 3060 box

**Phase 1 — `phase1/`**
- `brain.py` — the persistent project brain (treatment, visual language, brand,
  inspiration, knowledge bank, series bible). Standalone; does NOT touch WorldState.
- `phase1_tools.py` — 8 MCP tools: `start_project`, `set_visual_language`,
  `set_brand_guidelines`, `add_inspiration`, `add_knowledge`, `add_to_bible`,
  `import_episode`, `get_brain`.
- `PHASE1_INTEGRATION.md` — wiring (2 splices into mcp_server.py + Writer hookup)

**Phase 2 — `phase2/`**
- `model_registry.yaml` — backends + strengths/costs (Agent One: local WAN)
- `router.py` — scores a shot, picks a backend by tier/budget/constraints
- `dispatch.py` — runs the decision: registered renderer (api) or handoff packet
- `phase2_tools.py` — 3 MCP tools: `set_render_tier`, `route_preview`, `list_models`
- `PHASE2_INTEGRATION.md` — wiring + the Director change (replace Kling hardcode)

**Phase 0 — `phase0/`** (Agent Two stand-up overlay)
- `fork_agent_two.sh` — copies agent_one → agent_two, overlays registry, makes brain dir
- `model_registry.agent_two.yaml` — 3060-tuned registry (WAN → RunPod)
- `hermes_agent_two.mcp.json` — registers both servers with Hermes
- `PHASE0_FORK.md` — the 5 stand-up steps

**Phase 3 — `phase3/`**
- `editor.py` — shot registry + dependency graph + version-stamped staleness;
  `edit`, `affected_shots`, `rerender`, `mark_rendered`. Standalone; applies
  brain changes via brain.py's public mutators; re-renders via Phase 2 dispatch.
- `phase3_tools.py` — 6 MCP tools: `add_shot`, `edit`, `affected_shots`,
  `rerender`, `mark_rendered`, `list_shots`.
- `PHASE3_INTEGRATION.md` — wiring + the Director shot-registration step

**Phase 4 — `phase4/`**
- `rules.py` — typed rules engine (forbid/require, global/character/shot_type),
  persisted per project.
- `reviewer.py` — review agent: grades shots on rules + continuity + a pluggable
  vision hook; pluggable auto-fixer or escalation to Hermes.
- `phase4_tools.py` — 6 MCP tools: `add_rule`, `list_rules`, `remove_rule`,
  `review_report`, `review_shot`, `review_and_fix`. NOTE: its `add_rule`
  supersedes the old base `add_rule` (remove the old one — duplicate names break
  the server).
- `PHASE4_INTEGRATION.md` — wiring + migration + vision/fixer hook setup

**Harvest — `harvest/`** (shared libraries, used by BOTH modes)
- `filtersafe.py` — filter-safe language swaps + trigger-stacking checker
- `director_templates.py` — the 3 prompt formats as builders (char grid, 2x2, Seedance)
- `registry_additions.yaml` — `seedance` + `nano_banana` backends
- `HARVEST_INTEGRATION.md` — wiring + attribution (Tim Simmons / Theoretically Media)

**Phase 5 + Enrichment — `phase5/`**
- REPLACEMENTS (backward-compatible): `brain.py` (+ avoid/primary_reference/
  film_stock on VisualLanguage), `phase1_tools.py`, `director_templates.py`
  (avoid flows into prompts + `style_from_brain`), `editor.py` (ShotRecord +
  scene/candidates).
- NEW: `curate.py` (generate_variants / mark_hero / set_scene / list_scene),
  `phase5_tools.py` (5 MCP tools).
- `PHASE5_INTEGRATION.md` — includes the two-mode architecture decision.

---

## 4. Architecture (current)

```
EPISODO (episodic scripts) ─┐
                            ▼
                          HERMES (Kimi K2.6) ── commands both systems
                            │  MCP
        ┌───────────────────┴───────────────────┐
        ▼                                        ▼
   AGENT ONE (7900)                         AGENT TWO (3060)
   mcp_server.py                            mcp_server.py
     ├ Writer/Director/Reviewer (existing)    (identical)
     ├ brain.py  (Phase 1)                     (identical)
     ├ router.py + dispatch.py (Phase 2)       (identical)
     └ model_registry.yaml: local WAN          model_registry.yaml: runpod_wan
        ▼                                        ▼
   local ComfyUI/WAN, LTX, images           RunPod (video), local stills/LTX
   + Higgsfield/Martini (online)            + Higgsfield/Martini (online)
```

**Key fact:** of the 8 code/registry files, **7 are byte-for-byte identical**
across both systems. Only `model_registry.yaml` differs (local WAN ↔ runpod_wan).

---

## 5. Key design decisions (don't re-litigate)

- **Brain is standalone.** It persists its own JSON per project under a brain dir
  (env `AGENT_ONE_BRAIN_DIR`, default `./agentone_brain`). It deliberately does
  NOT modify Greg's existing WorldState — lowest-risk integration.
- **Router is decoupled.** It scores a loose **shot dict** (normalized to known
  fields; unknown fields ignored) so it doesn't depend on Greg's exact Shot class.
- **dispatch uses registered renderers.** Greg registers his existing render
  functions by backend name (`dispatch.register_renderer("comfyui_wan", fn)`).
  Backends with no renderer, or `mode: handoff`, return a clean handoff packet.
- **Agent Two = registry swap only.** No code divergence; the 3060's hardware
  reality lives entirely in `model_registry.yaml` (WAN → RunPod, tier cloud).
- **Modes:** `api` (pipeline renders it) vs `handoff` (router picks it, human/
  Hermes renders in that browser tool and drops the file back). Higgsfield +
  Martini are `handoff` until their APIs are confirmed.
- **Episodo** is upstream (writing layer), not a render backend. `import_episode`
  implements the handoff path (paste/point at the script); API pull is a later add.

---

## 6. Bugs found & fixed during testing (already handled)

- **Lip-sync mis-routing:** talking-head shots were going to WAN (no lip-sync).
  Fixed: lip-sync is now a hard capability filter; dedicated tools (HeyGen/
  OmniHuman) preferred over Martini's general dialogue when enabled.
- **Budget state leak:** setting a budget once meant you could never clear it
  (None was the "don't change" sentinel). Fixed with a proper `_UNSET` sentinel;
  budget persists when omitted, clears on explicit null. The MCP tool only
  touches budget when the user passes it.
- **LTX clip cap (Agent Two):** an arbitrary 4s cap pushed 5s drafts to RunPod;
  set to 5s to keep short drafts local.

---

## 7. Open decisions / TODOs

1. **Connection modes** — confirm whether Episodo, Higgsfield, Martini expose
   usable APIs (→ promote to `mode: api`) or stay handoffs.
2. **`runpod_wan` renderer wrapper** — NOT yet written. Greg needs (or Claude can
   write) a `fn(shot, decision) -> output_path` wrapping his existing RunPod
   pod-up → render → pull flow, registered under `runpod_wan` on Agent Two.
3. **Agent Two coexistence** — local image render vs resident Gemma: time-slice
   (unload Gemma) or push all video to cloud. Defaulted to time-slice in the guide.
4. **Sub-agent model** — Writer/Director/Reviewer on local Ollama (free) vs Kimi.
5. **Cost ceiling** — per-project budget before escalating to online tier.
6. **Shared output path** — confirm where renders land so Agent One/Two don't
   collide, e.g. `renders/<system>/<project>/<episode>/<shot_id>.mp4`.
7. **Base agent_one source not seen by Claude.** `mcp_server.py`, the agents,
   `world.py`, and the RunPod manager live on Greg's machine; Claude has only
   built the Phase 1/2/0 additions. Any change to those base files needs Greg to
   share them first.

---

## 8. Build complete — remaining work is integration

All four phases are built and tested in isolation. What's left is on Greg's side,
wiring the drop-ins into the live system. Integration checklist:

**Per phase — two splices into `mcp_server.py`:**
- [ ] import the phase's `*_tools` + `*_NAMES`
- [ ] add `+ phaseN_tools()` to `list_tools()`
- [ ] add the `if name in PHASEN_NAMES:` branch to `call_tool()`
  (all four phases follow the identical pattern)

**Phase-specific:**
- [ ] Phase 1 — optional: prepend `Brain.load(project).to_summary()` to the
      Writer/Director prompt so generation reads the brain.
- [ ] Phase 2 — register existing renderers via `dispatch.register_renderer(...)`;
      replace the Director's hard-coded Kling call with `dispatch.render_shot(...)`.
- [ ] Phase 3 — in the Director, `reg.upsert_shot(...)` each shot with derived
      deps and `reg.record_render(...)` after a successful render.
- [ ] Phase 4 — **remove the old base `add_rule`** (Phase 4's supersedes it);
      optionally `register_vision_checker(...)` and `register_fixer(...)`.

**Still to write (optional hooks, not blocking):**
- [ ] `runpod_wan` renderer wrapper for Agent Two (pod-up → render → pull as
      `fn(shot, decision) -> path`).
- [ ] vision checker fn (wardrobe/palette/likeness) backed by a vision model.
- [ ] auto-fixer fn (LLM prompt rewrite) — else Phase 4 escalates to Hermes.

**Full module set (10 files), verified to import together with no duplicate tool
names — 23 MCP tools total across the four phases:**
`brain.py · phase1_tools.py · router.py · dispatch.py · phase2_tools.py ·
editor.py · phase3_tools.py · rules.py · reviewer.py · phase4_tools.py`

The system now matches InVideo Agent One's three defining features (persistent
brain, automatic model routing, surgical multi-shot editing) plus built-in review.

---

## 9. Working-style notes (for a smooth session)

- Greg is action-first and wants **complete, ready-to-deploy files with exact
  paths** — no placeholder stubs. Smoke-test before handing over.
- Keep explanations concise and plain-English (self-described novice level), but
  the code can be sophisticated.
- Prefer local/self-hosted; cost-conscious (default to free local, escalate on opt-in).
- Build **one phase at a time**, verify, then move on.
