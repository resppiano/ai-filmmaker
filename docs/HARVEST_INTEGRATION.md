# Harvest — Theoretically Media Pipeline → Agent One/Two

What we pulled from Tim Simmons / Theoretically Media's AI Film Production
Pipeline and adapted into our autonomous system. Four drop-ins. None touch your
base files; all follow the same decoupled pattern.

*Craft credit: Tim Simmons · Theoretically Media. Methodology adapted, not copied
verbatim.*

---

## Files

| File | Purpose |
|---|---|
| `filtersafe.py` | Filter-safe language swaps + trigger-stacking checker |
| `director_templates.py` | The 3 prompt formats (char grid, 2x2 scene grid, Seedance) as builders |
| `registry_additions.yaml` | `seedance` + `nano_banana` backend entries |
| this guide | wiring |

---

## 1. New backends — paste into `model_registry.yaml`

Add the two entries from `registry_additions.yaml` under `backends:` (both Agent
One and Agent Two). They're `mode: handoff` by default (run them in your
generator); flip to `api` and register a renderer when you wire one up.

- `seedance` (video, online) — the Seedance 2.0 path
- `nano_banana` (image, online) — Nano Banana Pro for grids/keyframes

The router will now pick `nano_banana` for character-ref / keyframe work and
`seedance` for cinematic hero video, automatically.

---

## 2. Filter-safe — wire into the Director (pre-render pass)

Run every prompt through `safe_text` before it goes to dispatch. One line:

```python
from filtersafe import safe_text, load_swaps

swaps = load_swaps(path=f"{brain_dir}/{project}.swaps.json")   # per-project, optional
prompt = safe_text(raw_prompt, swaps)["text"]                  # filter-safe
# then dispatch.render_shot({... "prompt": prompt ...}, project=project)
```

`director_templates.py` already applies `safe_text` internally, so prompts built
through the templates are safe by default — this line is for any prompt you build
by hand.

**Per-project vocabulary:** the default swaps use an action-thriller example.
Drop a `<project>.swaps.json` (`{"avoid":"use", ...}`) in the brain dir to add
your story's own neutral terms; `load_swaps` merges it over the defaults.

---

## 3. Filter-safe — wire into the Reviewer (Phase 4 check)

Make the Reviewer warn when a prompt stacks triggers. Add to `reviewer.py`'s
`review_shot`, after the rules loop:

```python
from filtersafe import check_stacking
findings += check_stacking((rec.content or {}).get("prompt", ""))
```

Now `review_report` flags any shot whose prompt stacks >2 trigger categories in
one sentence — caught before you spend a render.

---

## 4. The three prompt templates — Director methodology

`director_templates.py` gives the Director three proven builders alongside your
Kling two-prompt method:

```python
import director_templates as DT

# character reference grid (generate ~30 → 120 picks)
DT.character_ref_grid(genre=..., character_names="@mara", ref_tags="@mara", ...)

# 2x2 scene grid (generate ~100 → 400 picks)
DT.scene_grid_2x2(genre=..., scene_summary=..., ref_tags="@mara @op", ...)

# Seedance 2.0 video (2-3 shots/clip, refs carry appearance)
DT.seedance_video(style=..., duration=10,
    characters=[{"name":"Mara","tag":"@mara","desc":"fitted coat"}],
    shots=[{"name":"Threshold","camera":"Medium Shot","action":"..."}])
```

Map brain fields in: pull `genre/tone` from the treatment, look from
visual_language, and `desc`/`ref_tags` from the bible characters. Missing fields
render as a clear `[FIELD]` marker so nothing drops silently.

---

## 5. Craft rules → into the brain

Two standing principles from the source, worth locking once per project:

```
set_visual_language  grade="2K film grain (NOT 4K — 4K loses grain)"
add_rule  scope=global kind=require terms=["@"] severity=warn
          description="video prompts must reference curated stills via @ tags"
```

Plus the core principle baked into the templates: **let reference images carry
appearance; keep prompt text on action + camera** — this is both a filter-safety
win and a consistency win.

---

## 6. The gap this surfaces — Phase 5 (not built)

The source's biggest idea Agent One *doesn't* have: **volume generation + human
curation.** "30+ grids per character, 100+ scene grids, pick the heroes." Our
router renders one shot → one output; there's no generate-N-candidates → curate →
promote-hero loop, and no `curated/hero` selection state.

That's the natural **Phase 5**: a `variants(shot, n)` step that generates a batch,
a curation gate (`mark_hero`), and shot-registry status for `candidate` vs
`hero`. The dependency tracking from Phase 3 already gives us the hooks. Say the
word and it's the next build.

---

## 7. Limitations (honest notes)

- **Omit-style swaps** (e.g. revenge → removed) can leave slightly awkward grammar
  ("a tale of and history…"). They're filter-safe but may want a light human
  read. Most swaps are clean 1:1 replacements.
- The default swap list is **genre-specific** (action/thriller). For other genres,
  add a project swaps file (§2) — the engine is data-driven on purpose.
- `seedance` / `nano_banana` are `handoff` until you confirm an API and register
  a renderer.
