# Phase 3 — Integration Guide (Multi-Shot Editing)

Two new files. Same two-splice wiring into `mcp_server.py`, plus a small step in
the Director: register each shot (with its dependencies) as you produce it, so
edits can later find and re-render exactly the right shots.

---

## 1. Drop the files in

```
agentone/
  editor.py          ← NEW (shot registry + dependency graph + edit/rerender)
  phase3_tools.py    ← NEW (6 MCP tools)
  brain.py, router.py, dispatch.py, phase1/2_tools.py   ← unchanged
```

`editor.py` imports `brain.py` and `dispatch.py` (already present). Stdlib only.

---

## 2. Two edits to `mcp_server.py` (extends Phases 1–2)

```python
from phase3_tools import phase3_tools, handle_phase3, PHASE3_NAMES        # + this
```

```python
@self.server.list_tools()
async def list_tools():
    return [...9...] + phase1_tools() + phase2_tools() + phase3_tools()   # + phase3_tools()
```

```python
@self.server.call_tool()
async def call_tool(name, arguments):
    if name in PHASE1_NAMES: return [TextContent(type="text", text=handle_phase1(name, arguments))]
    if name in PHASE2_NAMES: return [TextContent(type="text", text=handle_phase2(name, arguments))]
    if name in PHASE3_NAMES:                                              # + this block
        return [TextContent(type="text", text=handle_phase3(name, arguments))]
    # ...existing...
```

New tools: `add_shot`, `edit`, `affected_shots`, `rerender`, `mark_rendered`,
`list_shots`.

---

## 3. The Director step — register shots as you make them

For edits to propagate, the editor needs to know each shot and what it depends
on. As the Director produces a shot, register it and record its render:

```python
import editor as E

reg = E.ShotRegistry.load(project)

# build the dependency list from the shot's cast/location (+ visual_language, brand)
deps = E.derive_deps({"characters": shot["cast"], "location": shot.get("location")})

reg.upsert_shot(
    id=shot["id"],                 # stable id, e.g. "S1E01_004"
    spec=shot["router_fields"],    # subject, fidelity, duration_seconds, ...
    content=shot["creative"],      # prompt, dialogue, etc.
    depends_on=deps,
    order=shot["order"],
)
reg.save()

# after dispatch.render_shot(...) returns "rendered":
reg.record_render(shot["id"], backend=result["decision"]["backend"],
                  output=result["result"])
reg.save()
```

That's the whole hookup. If you skip `depends_on`, `derive_deps` infers
`visual_language` + `brand` automatically (so a global look change still
re-stales every shot) — you just won't get per-character propagation until you
pass the cast.

---

## 4. The editing workflow (what Hermes does)

```
edit  character:"Dan Retriever"  {"look": "red blazer"}
        → updates the bible, bumps Dan's version, marks his shots stale
affected_shots  character:"Dan Retriever"     (optional dry run first)
rerender                                       → re-renders ONLY the stale shots
```

- **Targets:** `character:<name>`, `visual_language`, `brand`, `treatment`,
  `location:<name>`, `rule:<id>`.
- Character / visual_language / brand / treatment edits are written into the
  **brain** automatically. Location / rule edits are dependency-only (they
  re-stale the tagged shots; there's no brain field to write).
- `rerender` with no ids re-renders everything currently stale; pass `shot_ids`
  to target specific ones.

### Handoff shots
If a stale shot routes to a handoff backend (Higgsfield/Martini), `rerender`
returns a handoff packet and marks the shot `handoff` (not re-flagged stale).
After you render it manually, close the loop:

```
mark_rendered  shot_id="S1E01_004"  output="renders/.../S1E01_004.mp4"
```

---

## 5. How "stale" is computed (so it's predictable)

Each entity has a **version**. When a shot renders, it stamps the version of
every dependency it rendered against. An `edit` bumps the target's version → any
shot whose stamped version is now behind is stale. This means:
- multiple edits stack correctly (no lost updates),
- a shot rendered after an edit isn't wrongly flagged,
- `list_shots` always shows the true current state.

---

## 6. Agent Two

Identical — same two files, same wiring. `rerender` calls the same Phase 2
dispatch, so on Agent Two stale shots re-render through *its* registry (RunPod
for heavy video) with no change. Point `AGENT_ONE_BRAIN_DIR` at the agent_two
brain dir as before; the shot registry lives there too.

---

## 7. Quick self-test

```bash
python3 - <<'PY'
import editor as E
p="selftest"
reg=E.ShotRegistry.load(p)
reg.upsert_shot("a", {"fidelity":"draft"}, depends_on=E.derive_deps({"characters":["Dan"]})); reg.save()
print(E.affected_shots(p, "character:Dan"))     # -> a
print(E.edit(p, "character:Dan", {"look":"red"}))  # -> a stale
print(E.ShotRegistry.load(p).to_summary())
PY
```
