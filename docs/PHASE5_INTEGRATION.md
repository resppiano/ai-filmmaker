# Phase 5 + Enrichment — Integration Guide

Two things here: the **shared brain enrichment** (3 new style fields) and the
**thin Phase 5** (variants + hero pick + scenes). Plus the architecture decision
that keeps Tim's pipeline a separate manual-mode skill.

---

## A. Two-mode architecture (the decision — read first)

There are **two filmmaking workflows, one shared foundation.** They are NOT
merged.

```
              SHARED CORE  (libraries + conventions)
   brain schema · folder conventions · filtersafe.py ·
   director_templates.py · model_registry · prompt templates
        │                                        │
        ▼                                        ▼
  MANUAL MODE                              AUTOPILOT
  Tim's SKILL.md pipeline                  Agent One / Two
  run in Cowork / Claude Code              Hermes-commanded, MCP
  human-driven, doc outputs                autonomous, tool outputs
  OWNS rich curation                       generates + accepts a pick
        │                                        │
        └──────── same brain, same look ─────────┘
```

- **Manual mode** = Tim Simmons / Theoretically Media pipeline. Ship it as its
  own skill ("film creation — manual"). It owns the volume-and-curate flow,
  which is inherently human.
- **Autopilot** = Agent One. Stays lean. Phase 5 here is deliberately thin: it
  generates options and accepts a human's hero pick — it does NOT rebuild
  curation.
- They share the libraries (`filtersafe.py`, `director_templates.py`), the brain
  schema, and the folder conventions — so a project flows between them.

Use whichever fits the moment; don't fold them into one bloated system.

---

## B. Shared enrichment — 3 new visual-language fields

Drop-in **replacements** (backward-compatible — old brain files load, new fields
default empty):

- `brain.py` — `VisualLanguage` gains `primary_reference`, `film_stock`, `avoid`.
- `phase1_tools.py` — `set_visual_language` advertises the three new fields.
- `director_templates.py` — image builders now fold the `avoid` negatives into
  the grounding line instead of hardcoding them; new `style_from_brain(project)`
  helper extracts style fields so a builder can be splatted:

```python
import director_templates as DT
grid = DT.character_ref_grid(**DT.style_from_brain(project),
                             character_names="Mara", ref_tags="@mara")
# → negatives from brain.visual_language.avoid appear as "Avoid: no neon, ..."
```

Set them once per project (via `set_visual_language`): `primary_reference`
("The Lighthouse meets Arrival"), `film_stock` ("heavy 35mm grain, 2K"), and
`avoid` (["no neon", "no digital sheen", ...]).

---

## C. Phase 5 — thin variants + hero + scenes

Files:
- `editor.py` — **replacement**: `ShotRecord` gains `scene` and `candidates`
  (backward-compatible).
- `curate.py` — NEW: the variant/hero/scene operations.
- `phase5_tools.py` — NEW: 5 MCP tools.

Wiring (same pattern):
```python
from phase5_tools import phase5_tools, handle_phase5, PHASE5_NAMES
return [...] + phase1_tools() + phase2_tools() + phase3_tools() + phase4_tools() + phase5_tools()
if name in PHASE5_NAMES:
    return [TextContent(type="text", text=handle_phase5(name, arguments))]
```

Workflow:
```
generate_variants  shot_id=sh1  n=4     → renders 4 candidates (status: candidates)
list_candidates    shot_id=sh1          → see them
mark_hero          shot_id=sh1  choice=2   → candidate #2 becomes the shot's output
   (choice may also be a candidate id, or a FILE PATH — e.g. a hero you curated
    in the manual workflow and want to register back into autopilot)
set_scene / list_scene                  → light scene grouping
```

- API backends render N candidates (your renderer should vary the seed using the
  `variant` field in the payload). Handoff backends return **one** "make N
  variants" instruction — because that work is manual anyway.
- `mark_hero` is the seam between the two modes: a frame curated by hand in manual
  mode becomes the autopilot shot's output by passing its path.

---

## D. Backward compatibility

All four replacement files load your existing `*.brain.json` / `*.shots.json`
untouched — new fields simply default. No migration needed. Verified.

---

## E. Files to replace vs add

| Action | Files |
|---|---|
| Replace | `brain.py`, `phase1_tools.py`, `director_templates.py`, `editor.py` |
| Add | `curate.py`, `phase5_tools.py` |

Total MCP tools across phases 1–5: **28**, no duplicate names.
