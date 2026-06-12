# Agent One — InVideo-Parity Roadmap

**Goal:** Turn the existing local `agent_one` build into a clone of InVideo's *Agent One* — a director-in-the-chair AI filmmaking agent with a persistent project "brain," automatic per-shot model selection, and surgical multi-shot editing — with **Hermes (Kimi K2.6)** as the commander on top.

**Owner:** Greg Jones
**Stack:** Ubuntu dual-GPU rig (RTX 3060/CUDA for LLM inference, RX 7900 XTX/ROCm for ComfyUI), Soto Mini (n8n/Docker), MacBook Air, RunPod for cloud GPU render.
**Status:** Planning. Phases 1–4 below are not yet built; the "Have today" inventory is.

---

## 1. Where we are today

The current `agent_one` package already exists and works, commanded by Hermes over MCP:

| Component | What it does | State |
|---|---|---|
| WorldState | Persistent project memory (characters, locations, style, continuity) | built |
| Writer agent | Logline → script, extracts cast + locations | built |
| Director agent | Kling two-prompt methodology, 7–10s clips, frame-extract continuity | built (Kling-only) |
| Reviewer agent | Basic QA pass | built (basic) |
| Tool integrations | ComfyUI + Kling | built |
| RunPod manager | Pod start/stop/status lifecycle | built |
| MCP server | 9 tools exposed to Hermes (`make_film`, `write_script`, `direct_shots`, `review_shots`, `add_rule`, `get_world`, `pod_up`, `pod_down`, `pod_status`) | built |
| Hermes wiring | Hermes commands Agent One as MCP server (stdio) | built |

**The command relationship stays the same:** Hermes sits on top and issues orders; the Writer / Director / Reviewer execute them. Nothing in this roadmap replaces Hermes — it expands what Hermes can command.

---

## 2. External services in your stack

Three outside tools plug into the pipeline. They sit at different layers — one upstream (writing), two downstream (render). Connection mode (headless API vs. browser handoff) is unconfirmed for all three and is a research spike before the phase that needs them.

| Service | Layer | Role | Connection |
|---|---|---|---|
| **Episodo** | upstream (writing) | Episodic scripts / season + episode structure, series bible | **TBD — default handoff** |
| **Higgsfield** | downstream (render) | Cinematic camera-move hero shots | TBD — likely handoff |
| **Martini AI** | downstream (render) | Director-grade multi-model cloud (fronts Veo 3.1 / Kling Pro / Sora / Seedance), timeline, XML export | browser-first → likely handoff |

"Handoff" means Agent One emits an exact spec and Hermes tells you to run it in that tool, then drop the result back into a shared folder. If any of them turns out to have a usable API, it gets promoted to a direct integration.

---

## 3. InVideo Agent One — feature map

What InVideo ships vs. what we have. The two that actually *define* the product are the **model router** and **multi-shot editing**; everything else enriches the brain we already have.

| InVideo Agent One feature | Our build | Action |
|---|---|---|
| Persistent project "brain" (characters, locations, style, continuity) | WorldState | have it |
| Autopilot (one prompt → whole film) | `make_film` | have it |
| Director-in-the-chair (shot-by-shot) | granular MCP orders | have it |
| Review Agents (QA before it returns to you) | Reviewer | harden (Phase 4) |
| Standing rules (tone / pacing / format) | `add_rule` | expand (Phase 4) |
| **Treatment** (rich creative-vision kickoff) | logline only | build (Phase 1) |
| **Inspiration** (reference images / video / links) | none | build (Phase 1) |
| **Knowledge bank** (scripts, specs, briefs) | none | build (Phase 1) |
| **Visual language / brand guidelines** | partial (style in WorldState) | formalize (Phase 1) |
| **Episodic / series structure** | none | add via Episodo (Phase 1) |
| **Model router** ("picks the model, you never see the picker") | Director hardwired to Kling | build (Phase 2) |
| **Multi-shot editing** ("change one thing, update every clip") | none | build (Phase 3) |
| Real-time multiplayer collaboration | n/a (solo, local) | skip — see §8 |

---

## 4. Target architecture

```
                    EPISODO  (episodic scripts / series bible)
                       │  script + season/episode structure
                       ▼
            YOU (chat / Telegram / Discord)
                       │
                       ▼
            ┌────────────────────┐
            │  HERMES (Kimi K2.6)│   commander — own memory, skills, gateways
            └────────────────────┘
                       │  MCP tool calls
                       ▼
   ┌─────────────────────────────────────────────────────┐
   │              AGENT ONE  (MCP server)                 │
   │                                                      │
   │   Writer ──▶ Director ──▶ Reviewer      (have today) │
   │                                                      │
   │   The brain / WorldState                (have today) │
   │     └─ series bible: recurring cast, arcs, episodes  │  ← Episodo feeds this
   │   Model router          ── auto-picks model per shot │  ← NEW
   │   Multi-shot editor     ── change one, update all    │  ← NEW
   │   Treatment intake      ── creative kickoff          │  ← NEW
   │   Knowledge bank        ── scripts, briefs, refs     │  ← NEW (Episodo scripts land here)
   │   Rules engine          ── standing creative rules   │  ← NEW/expand
   └─────────────────────────────────────────────────────┘
                       │
                       ▼
        Render backends:
        local ComfyUI (WAN 2.2) · LTX-Video · local image gen
        Higgsfield · Martini AI            (online tier)
        RunPod (cloud GPU lifecycle)
```

Episodo sits at the very top of the writing layer; its scripts and series bible flow into the brand-new knowledge bank and the brain, then the existing Writer takes over.

---

## 5. Episodo — the episodic script layer

Episodo's job: turn a series concept into a season/episode structure and per-episode scripts, with continuity across episodes (recurring characters, running arcs). This matters most for your serialized work — e.g. **Fur-Reel News**, where Dan Retriever and Allison Catpurr recur every episode.

**Flow into Agent One:**
1. Episodo produces the episode script + series bible (cast, arcs, tone).
2. The script lands in the **knowledge bank**; the series bible becomes standing **brain** entries so continuity holds across every episode you produce.
3. The **Writer** reads that script instead of inventing one from a logline, then extracts cast + locations as it already does.
4. Director → router → render proceed normally.

**Connection (TBD):**
- *If Episodo has an API* → add `import_episode(source)` that pulls the script + bible directly into the knowledge bank and brain.
- *If browser-only* → you export the episode from Episodo and Agent One ingests the file via `add_knowledge(doc, kind="episode")`; the bible is registered with `add_to_bible(...)`. Same destination, manual step.

Either way the brain is the single source of truth, so the series stays consistent no matter which tool wrote the script.

---

## 6. The build, phase by phase

### Phase 1 — Treatment + Brain upgrade (now includes series support)
**Why first:** cheapest, highest leverage. Everything downstream is more consistent once the brain is richer. Mostly schema + tool plumbing on top of what exists.

**What we build**
- Expand WorldState to hold: a **treatment** (logline + vision + tone + format), a **visual language** block (palette, look, lensing, grade), **brand guidelines**, **inspiration refs**, a **knowledge bank**, and a **series bible** (recurring cast, arcs, episode list) for episodic work.
- Intake helpers so Hermes can populate the brain conversationally, and ingest Episodo episode scripts.

**New MCP tools (Hermes can call)**
- `start_project(treatment)` — open a project from a full treatment, not just a logline
- `set_visual_language(palette, look, grade, lensing)` — lock the look once
- `add_inspiration(ref, note)` — register an image/video/link as visual reference
- `add_knowledge(doc, kind)` — drop a script/brief/spec/episode into the bank
- `add_to_bible(entity)` / `import_episode(source)` — series continuity + Episodo ingestion
- (existing `add_rule`, `get_world` stay)

**Files touched:** `agentone/world.py` (schema + bible), new `agentone/intake.py`, `mcp_server.py` (+~5 tools).
**Effort:** small–medium. **Depends on:** nothing (Episodo connection mode can be resolved in parallel).

---

### Phase 2 — Model router
**Why:** the headline Agent One behavior — *you never see the model picker.* Today the Director assumes Kling. The router lets each shot go to the best generator automatically.

**Scope (per your decision)**
- **Local tier (default, free):** ComfyUI / WAN 2.2 (RX 7900 XTX, ROCm), LTX-Video, local image generation.
- **Online tier (opt-in escalation):** Higgsfield, Martini AI.

**What we build**
- `model_registry.yaml` — one entry per backend: strengths (dialogue/lip-sync, photoreal, fast action, stylized, cinematic camera moves, image), cost, tier (local/online), max clip length, frame-control support, and a `mode: api | handoff` flag.
- `router.py` — scores each shot against the registry and picks a backend:
  - cinematic camera-move hero shot → Higgsfield or Martini (online)
  - fast photoreal action → Kling / (Martini→Veo/Seedance)
  - cheap draft / previz / B-roll → local WAN or LTX
  - any still / keyframe → local image gen
- Director calls `router.pick(shot)` instead of hardcoding Kling. Hermes still just says "make the film."

**Integration caveat:** ComfyUI and LTX automate cleanly headless. **Higgsfield and Martini are browser-first** — confirm whether each exposes a usable API. If not, the router still *selects* them, but render becomes a **guided handoff**. The `mode` flag makes the pipeline handle both paths.

**New MCP tools**
- `set_render_tier(local | online | auto)` — standing preference
- `route_preview(shot_id)` — show which model the router would choose and why (sanity-check before spending)

**Files touched:** new `model_registry.yaml`, new `agentone/router.py`, `agentone/agents/director.py`, `mcp_server.py` (+2 tools).
**Effort:** medium. **Depends on:** Phase 1. Needs an API check on Higgsfield + Martini.

---

### Phase 3 — Multi-shot editing
**Why:** the other signature feature — *change one thing, update every affected clip.* Most technically involved, so it comes after the brain is solid.

**What we build**
- Dependency tracking in WorldState: every shot records which entities it uses (character, location, rule, visual-language version).
- An `edit(change)` flow: change a character/location/rule/look → re-render only the dependent shots, not the whole film.
- A diff/preview so Hermes can report "this change affects 6 of 22 shots; re-render them?" before spending GPU time.

**New MCP tools**
- `edit(target, change)` — e.g. `edit("character:Dan", "switch jacket to red")`
- `affected_shots(target)` — dry run: list which shots a change touches
- `rerender(shot_ids)` — re-run only those shots through the router

**Files touched:** `agentone/world.py` (dependency graph), new `agentone/editor.py`, `mcp_server.py` (+3 tools).
**Effort:** medium–large. **Depends on:** Phases 1 + 2.

---

### Phase 4 — Review + rules hardening
**Why:** matches InVideo's "Review Agents." Turns the basic Reviewer into real built-in QA.

**What we build**
- Reviewer checks each generation against standing rules + visual language + continuity (incl. series bible), flags drift (wardrobe, palette, likeness), and either auto-fixes or escalates to Hermes with a clear reason.
- Rules engine: formalize `add_rule` into a typed rules layer the Reviewer enforces on every shot.

**New / changed MCP tools**
- `list_rules()` / `remove_rule(id)` — manage standing rules
- `review_report(project)` — full QA report with flagged shots

**Files touched:** `agentone/agents/reviewer.py`, new `agentone/rules.py`, `mcp_server.py` (+tools).
**Effort:** medium. **Depends on:** Phases 1–3.

---

## 7. Model router — registry sketch (Phase 2 reference)

| Backend | Tier | Best for | Clip len | Frame control | Integration |
|---|---|---|---|---|---|
| ComfyUI / WAN 2.2 | local | drafts, B-roll, stylized, previz | short | yes | headless API |
| LTX-Video | local | fast motion drafts, cheap iterations | short | partial | headless |
| Local image gen (ComfyUI) | local | keyframes, stills, reference frames | n/a | n/a | headless |
| Higgsfield | online | cinematic camera moves, hero shots | short | check | confirm API / else handoff |
| Martini AI | online | director-grade multi-model (Veo/Kling/Sora/Seedance), timeline, XML export | per model | yes (start/end on several) | browser-first → likely handoff |

*(Kling, HeyGen, OmniHuman already in your stack and can be added as registry entries later. Routing to Martini is one way to reach Veo/Kling Pro/Sora/Seedance without separate integrations. Episodo is NOT in this table — it's an upstream script service, not a render backend; see §5.)*

---

## 8. Suggested sequence & milestones

1. **Phase 1** — brain upgrade + series support + Episodo ingestion. Milestone: Hermes opens a project from a treatment or an Episodo episode, locks a visual language, and continuity survives across episodes.
2. **Connection checks** — confirm Episodo, Higgsfield, and Martini automation paths (API vs handoff). Quick research spike.
3. **Phase 2** — model router. Milestone: "make the film" auto-routes each shot without you touching a picker; `route_preview` shows the reasoning.
4. **Phase 3** — multi-shot editing. Milestone: change one character/look and only affected shots re-render.
5. **Phase 4** — review + rules hardening. Milestone: Reviewer enforces rules + bible continuity and flags drift automatically.

---

## 9. What we're deliberately skipping

- **Real-time multiplayer collaboration.** InVideo and Martini both sell this. You're solo on local hardware — pure cost, zero benefit. Skip unless you bring on collaborators.
- **A hosted web UI (for now).** Hermes is your interface. A Streamlit/Next cockpit can come later; not needed for parity.

---

## 10. Open decisions

1. **Episodo connection** — API (→ `import_episode`) or browser-only (→ export + `add_knowledge`)? Resolve before/with Phase 1.
2. **Higgsfield / Martini access** — drivable headless, or guided handoffs? Resolve before Phase 2.
3. **Sub-agent model** — Writer/Director/Reviewer on local Ollama (free) or Kimi (matches Hermes)? Set in `config.yaml`.
4. **Cost ceiling** — per-project credit budget the router respects before escalating to the online tier?
5. **Shared output path** — confirm where renders/handoffs land (e.g. `renders/<project>/<episode>/<shot_id>.mp4`).
