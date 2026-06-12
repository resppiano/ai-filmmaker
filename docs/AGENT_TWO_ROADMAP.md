# Agent Two — InVideo-Parity Roadmap (2nd film system)

**Goal:** Stand up a second, independent InVideo *Agent One*-style filmmaking agent — the `agent_two` system — running on the **Agent Two** box, forked from the proven `agent_one` build. Same parity targets (persistent "brain," automatic per-shot model selection, surgical multi-shot editing), **Hermes (Kimi K2.6)** still commanding. The only real divergence is the render layer, because Agent Two's hardware is the light, always-on box — see §0.

**Owner:** Greg Jones
**Box:** Agent Two = RTX 3060 / 12GB / **CUDA**, currently the always-on assistant brain (Gemma 4 E4B resident, ~9.6GB) that Hermes + Pi hit for day-to-day work.
**Status:** Planning / greenfield. Unlike Agent One, nothing of this system is stood up on Agent Two yet — we fork the `agent_one` package, then adapt the render tier.

---

## 0. Why a second film system — and how the two divide labor

Running two film systems only makes sense if they don't fight over the same GPU. They don't:

- **Agent One (7900 XTX, 24GB, ROCm)** — the heavy production house. Owns local ComfyUI/WAN 2.2 video render. Primary, high-fidelity work; long jobs.
- **Agent Two (3060, 12GB, CUDA)** — the always-on assistant brain **and** a light, fast film system. CUDA makes ComfyUI pleasant for **images/keyframes**, but 12GB (most of it spent on the resident assistant model) means **heavy local video isn't viable concurrently**. So Agent Two's film mode leans on **RunPod (cloud GPU)** and the **online tier (Higgsfield, Martini)** for actual video, and uses the local card for stills, keyframes, and light LTX drafts only.

**Division of labor:**

| Job | Goes to |
|---|---|
| Heavy / hero local video render | Agent One (7900) |
| Always-on assistant + light coding | Agent Two (3060) |
| Image / keyframe / reference gen | Agent Two (CUDA is cleaner) — or either |
| Fast second-pipeline film work (parallel show, quick turnaround) | Agent Two → RunPod + online tier |
| Two films rendering at once | One on each box, in parallel |

Net effect: you can have Agent One grinding a long render while Agent Two writes, storyboards, makes keyframes, and farms its video out to RunPod/online — true parallelism instead of one box bottlenecking everything.

---

## 1. Where we start (fork map)

Nothing runs on Agent Two yet. Everything below is **forked from the working `agent_one` package**, then re-pointed at Agent Two's hardware and a second project store.

| Component | Source | Action on Agent Two |
|---|---|---|
| WorldState | agent_one | fork → separate project store for Agent Two films |
| Writer agent | agent_one | fork as-is (machine-agnostic) |
| Director agent | agent_one | fork; re-point render to Agent Two tier (§2 router) |
| Reviewer agent | agent_one | fork as-is |
| ComfyUI integration | agent_one | re-point to **CUDA** ComfyUI on the 3060 (images/keyframes + light LTX) |
| RunPod manager | agent_one | fork — **more central here** (heavy video offloads to cloud) |
| MCP server (9 tools) | agent_one | fork; Hermes runs it as a 2nd MCP server (`agent_two`) |
| Hermes wiring | agent_one | add Agent Two as a second commanded server alongside Agent One |

**Command relationship unchanged:** Hermes sits on top of both systems. It can drive Agent One or Agent Two, or both in parallel. (Note: your "AgentTwo" persona with its own `soul.md` can also run film mode on-box; for parity this roadmap keeps Hermes as commander, with the persona available as an on-box operator.)

---

## 2. External services in your stack

Machine-agnostic — shared by both Agent One and Agent Two. Connection mode (headless API vs. browser handoff) is unconfirmed for all three; resolve before the phase that needs each.

| Service | Layer | Role | Connection |
|---|---|---|---|
| **Episodo** | upstream (writing) | Episodic scripts / season + episode structure, series bible | TBD — default handoff |
| **Higgsfield** | downstream (render) | Cinematic camera-move hero shots | TBD — likely handoff |
| **Martini AI** | downstream (render) | Director-grade multi-model cloud (fronts Veo 3.1 / Kling Pro / Sora / Seedance), timeline, XML export | browser-first → likely handoff |

For Agent Two these matter **more** than on Agent One, because the online tier + RunPod carry most of the heavy video load.

---

## 3. InVideo Agent One — feature map (identical parity targets)

The two features that *define* the product are the **model router** and **multi-shot editing**; the rest enriches the brain.

| InVideo Agent One feature | Agent Two build | Action |
|---|---|---|
| Persistent project "brain" | fork WorldState | build (fork) |
| Autopilot (one prompt → whole film) | `make_film` | build (fork) |
| Director-in-the-chair (shot-by-shot) | granular MCP orders | build (fork) |
| Review Agents (QA before return) | Reviewer | harden (Phase 4) |
| Standing rules (tone / pacing / format) | `add_rule` | expand (Phase 4) |
| **Treatment** (rich creative kickoff) | new | build (Phase 1) |
| **Inspiration** (image / video / link refs) | new | build (Phase 1) |
| **Knowledge bank** (scripts, specs, briefs) | new | build (Phase 1) |
| **Visual language / brand guidelines** | new | build (Phase 1) |
| **Episodic / series structure** | via Episodo | build (Phase 1) |
| **Model router** ("you never see the picker") | new — **tuned for 3060** | build (Phase 2) |
| **Multi-shot editing** ("change one, update all") | new | build (Phase 3) |
| Real-time multiplayer collaboration | n/a (solo, local) | skip — see §9 |

---

## 4. Target architecture (Agent Two)

```
                    EPISODO  (episodic scripts / series bible)
                       │
                       ▼
            YOU (chat / Telegram / Discord)
                       │
                       ▼
            ┌────────────────────┐
            │  HERMES (Kimi K2.6)│   commands BOTH Agent One and Agent Two
            └────────────────────┘
                       │  MCP tool calls
                       ▼
   ┌─────────────────────────────────────────────────────┐
   │            AGENT TWO  (MCP server, on 3060/CUDA)     │
   │                                                      │
   │   Writer ──▶ Director ──▶ Reviewer      (fork)       │
   │   The brain / WorldState  (fork, own store)          │
   │     └─ series bible (Episodo feeds this)             │
   │   Model router      ── 3060-aware: local stills,     │  ← NEW
   │                        cloud/online for heavy video  │
   │   Multi-shot editor ── change one, update all        │  ← NEW
   │   Treatment intake / Knowledge bank / Rules engine   │  ← NEW
   └─────────────────────────────────────────────────────┘
                       │
                       ▼
   Render backends (Agent Two tier):
     LOCAL (3060/CUDA):  ComfyUI image/keyframe gen · light LTX drafts
     CLOUD (primary):    RunPod GPU pods for heavy WAN/video
     ONLINE:             Higgsfield · Martini AI
```

The key contrast with Agent One: **local heavy video is replaced by RunPod + online** as the primary path, because the 3060 is busy being the assistant brain.

---

## 5. Episodo — the episodic script layer (shared)

Same as Agent One. Episodo writes the season/episode structure and per-episode scripts; the script lands in Agent Two's **knowledge bank** and the series bible becomes standing **brain** entries so continuity holds across episodes. Ideal for splitting a serialized show across both boxes — e.g. Agent One renders Episode 1's hero shots while Agent Two drafts and farms Episode 2.

- *Episodo API* → `import_episode(source)` pulls script + bible directly.
- *Browser-only* → export from Episodo, ingest via `add_knowledge(doc, kind="episode")`, register bible with `add_to_bible(...)`.

---

## 6. The build, phase by phase

### Phase 0 — Fork & stand up (Agent Two only)
**Why:** Agent One had its core already; Agent Two doesn't. This step exists only here.
- Fork `agent_one` → `agent_two`, separate project/WorldState store, separate config.
- Re-point ComfyUI to the 3060 CUDA instance; confirm it coexists with the resident assistant model (time-slice: unload Gemma when rendering images, or cap concurrent use).
- Register `agent_two` as a second MCP server in Hermes alongside `agent_one`.
**Milestone:** Hermes can issue `agent_two.make_film(...)` and get a (cloud/online-rendered) result back.

### Phase 1 — Treatment + Brain upgrade (+ series support)
Identical to Agent One: expand WorldState to hold treatment, visual language, brand guidelines, inspiration refs, knowledge bank, and a **series bible**. New tools: `start_project`, `set_visual_language`, `add_inspiration`, `add_knowledge`, `add_to_bible` / `import_episode`.
**Files:** `agent_two/world.py`, new `agent_two/intake.py`, `mcp_server.py` (+~5 tools).

### Phase 2 — Model router (3060-tuned)
**Scope adapted for Agent Two hardware:**
- **Local (3060/CUDA):** ComfyUI image/keyframe gen; **light LTX-Video drafts only** when the assistant model is unloaded.
- **Cloud (primary heavy path):** RunPod pods for WAN 2.2 / longer video.
- **Online tier:** Higgsfield, Martini.
- Router logic prefers **RunPod/online for any real video**, local card for stills/keyframes/quick LTX. `mode: api | handoff` flag per backend (Higgsfield/Martini likely handoff).
- New tools: `set_render_tier(local | cloud | online | auto)`, `route_preview(shot_id)`.
**Files:** `model_registry.yaml` (Agent Two variant), `agent_two/router.py`, `director.py`, `mcp_server.py`.

### Phase 3 — Multi-shot editing
Identical to Agent One: dependency tracking in WorldState; `edit(target, change)`, `affected_shots(target)`, `rerender(shot_ids)` — re-render only dependent shots (here, mostly via RunPod/online).

### Phase 4 — Review + rules hardening
Identical to Agent One: Reviewer enforces rules + visual language + series-bible continuity, flags drift, auto-fixes or escalates. `list_rules`, `remove_rule`, `review_report`.

---

## 7. Model router — registry sketch (Agent Two variant)

| Backend | Tier | Best for | Frame control | Integration |
|---|---|---|---|---|
| ComfyUI image gen (3060/CUDA) | local | keyframes, stills, reference frames | n/a | headless API (time-slice w/ assistant LLM) |
| LTX-Video (3060/CUDA) | local | short, light motion drafts | partial | headless (LLM unloaded) |
| WAN 2.2 on **RunPod** | cloud | heavy/longer video — **primary path** | yes | headless API (pod lifecycle) |
| Higgsfield | online | cinematic camera moves, hero shots | check | confirm API / else handoff |
| Martini AI | online | multi-model (Veo/Kling/Sora/Seedance), XML export | yes (several) | browser-first → likely handoff |

*(Contrast Agent One, where WAN runs locally on the 24GB 7900. On Agent Two, WAN moves to RunPod. Routing to Martini also reaches Veo/Kling Pro/Sora/Seedance without separate integrations. Episodo is upstream, not a render backend — see §5.)*

---

## 8. Suggested sequence & milestones

1. **Phase 0** — fork, re-point CUDA ComfyUI, register as 2nd MCP server. Milestone: Hermes drives `agent_two`.
2. **Phase 1** — brain + series support + Episodo ingestion.
3. **Connection checks** — Episodo / Higgsfield / Martini API vs handoff.
4. **Phase 2** — 3060-tuned router (RunPod/online primary for video).
5. **Phase 3** — multi-shot editing.
6. **Phase 4** — review + rules hardening.

---

## 9. What we're deliberately skipping

- **Real-time multiplayer collaboration** — solo, local; pure cost.
- **A hosted web UI (for now)** — Hermes is the interface.

---

## 10. Open decisions (Agent Two-specific in bold)

1. **Does Agent Two render any video locally, or push ALL video to RunPod/online?** Given the 3060 is the resident assistant brain, all-cloud video is the cleaner default; local stays images/keyframes only. Confirm.
2. **Assistant-model coexistence** — when Agent Two renders images locally, do we auto-unload Gemma (short `OLLAMA_KEEP_ALIVE`) and reload after, or reserve a VRAM budget? Affects how seamless film mode feels.
3. **Episodo connection** — API (`import_episode`) or browser export + `add_knowledge`?
4. **Higgsfield / Martini access** — headless or handoff?
5. **RunPod budget** — per-project credit ceiling before spinning pods?
6. **Shared output path** — where both boxes' renders land (e.g. `renders/<system>/<project>/<episode>/<shot_id>.mp4`), so Agent One and Agent Two outputs don't collide.
7. **Sub-agent model** — Agent Two's Writer/Director/Reviewer on the resident Gemma E4B (free, already loaded) or Kimi (matches Hermes)?
