# Phase 4 — Integration Guide (Review + Rules)

Three new files. Same two-splice wiring, plus one **migration** (retire the old
`add_rule`) and two optional hooks (vision checker, auto-fixer).

---

## 1. Drop the files in

```
agentone/
  rules.py           ← NEW (typed rules engine)
  reviewer.py        ← NEW (the review agent + pluggable hooks)
  phase4_tools.py    ← NEW (6 MCP tools)
  brain.py, editor.py, router.py, dispatch.py, phase1/2/3_tools.py  ← unchanged
```

Stdlib only (plus whatever your registered vision checker needs).

---

## 2. Two edits to `mcp_server.py` + one migration

```python
from phase4_tools import phase4_tools, handle_phase4, PHASE4_NAMES        # + this
```

```python
return [...9...] + phase1_tools() + phase2_tools() + phase3_tools() + phase4_tools()
```

```python
if name in PHASE4_NAMES:                                                  # + this block
    return [TextContent(type="text", text=handle_phase4(name, arguments))]
```

**MIGRATION (important):** Phase 4's `add_rule` replaces the old free-text
`add_rule` in your base 9 tools. **Remove the old `add_rule`** from your base
`list_tools()` and its handler branch — a duplicate tool name will break the
server. The new one is structured (forbid/require, scoped) and is what the
Reviewer enforces.

New tools: `add_rule`, `list_rules`, `remove_rule`, `review_report`,
`review_shot`, `review_and_fix`.

---

## 3. What the Reviewer checks

Every shot is graded **pass / warn / block** on three layers:

1. **Rules** (rules.py) — deterministic text checks. `forbid` terms must not
   appear; `require` terms must. Scoped `global`, `character:<name>` (only shots
   that depend on that character), or `shot_type:<subject>`. The check text
   includes the shot's prompt, dialogue, subject, AND the bible look/description
   of any character the shot depends on — so a canon wardrobe conflict is caught
   too.
2. **Continuity** — a shot that's never been rendered, or is stale vs the current
   brain (Phase 3 versioning), is flagged for re-render.
3. **Vision** — wardrobe/palette/likeness drift in the actual frame. PLUGGABLE
   (see §5). If no checker is registered, it's skipped with an info note.

`block` shots and stale shots come back in `needs_rerender`.

---

## 4. The review workflow (what Hermes does)

```
review_report                 → pass/warn/block for every shot
   (fix issues: edit a rule, edit the brain, or adjust shots)
rerender   shot_ids=[...]      → Phase 3 re-renders the flagged shots
review_report                 → confirm clean
```

`review_and_fix` automates the middle: with a fixer registered it rewrites
flagged shots; without one it escalates the findings to you with the exact
reasons, so you can decide.

---

## 5. Wire your vision model (optional but recommended)

Pixel-level QA needs a vision model — register one. The checker inspects a
rendered shot and returns findings:

```python
import reviewer as RV

def my_vision_check(rec, brain):
    # rec.output = the rendered file; compare against brain look / bible character look
    findings = []
    # e.g. call Hermes (multimodal) or a local Qwen-VL / LLaVA on rec.output ...
    # if wardrobe drift detected:
    #     findings.append({"check":"vision","severity":"warn",
    #                      "message":"Dan's blazer reads black, bible says navy"})
    return findings

RV.register_vision_checker(my_vision_check)
```

Until you wire this, the Reviewer still does rules + continuity (which catch a lot
on their own) and simply notes that visual QA was skipped.

## 6. Wire an auto-fixer (optional)

Rewriting a prompt needs an LLM, so the Reviewer won't fake it. Register a fixer
(backed by Hermes or a sub-agent) that returns updated content:

```python
def my_fixer(rec, findings, brain):
    # ask your LLM to amend rec.content given the findings + brain look
    # return e.g. {"prompt": "...amended..."} or None to escalate
    ...

RV.register_fixer(my_fixer)
# then: review_and_fix(apply=True)  → applies fixes; rerender the fixed shots
```

No fixer registered → `review_and_fix` escalates findings to you instead.

---

## 7. Agent Two

Identical — same three files, same wiring, same migration. Rules and reviews live
in the agent_two brain dir; `rerender` of flagged shots goes through Agent Two's
registry (RunPod) automatically.

---

## 8. Quick self-test

```bash
python3 - <<'PY'
import rules as RU, reviewer as RV, editor as E
from brain import Brain
p="selftest4"
Brain.load(p).add_bible_character("Hero", look="blue cloak").save()
rs=RU.RuleSet.load(p); rs.add(kind="forbid", terms=["gun"], severity="block",
                              description="no firearms"); rs.save()
reg=E.ShotRegistry.load(p)
reg.upsert_shot("s1", {"subject":"action"}, content={"prompt":"Hero with a gun"})
reg.record_render("s1", backend="comfyui_wan", output="/r/s1.mp4"); reg.save()
print(RV.review_report_text(p))   # s1 should BLOCK on 'no firearms'
PY
```
