# Phase 1 — Integration Guide (Treatment + Brain)

Two new files, two tiny edits to `mcp_server.py`, zero changes to your existing
WorldState. This is identical for **Agent One** and **Agent Two** (drop into the
forked `agent_two` package after Phase 0).

---

## 1. Drop the files in

Copy both into your package, next to `mcp_server.py`:

```
agentone/
  brain.py            ← NEW (the persistent project brain)
  phase1_tools.py     ← NEW (MCP tool surface for the brain)
  mcp_server.py       ← edit (2 small splices below)
  world.py            ← unchanged
  agents/...          ← unchanged
```

No new dependencies — `brain.py` is stdlib only. `phase1_tools.py` only needs
`mcp`, which you already have.

---

## 2. Two edits to `mcp_server.py`

**Edit A — import (top of file):**

```python
from phase1_tools import phase1_tools, handle_phase1, PHASE1_NAMES
# if your server imports as a package, use:  from .phase1_tools import ...
```

**Edit B — register the tools** in your `list_tools()` handler. Find where it
returns your 9 tools and append Phase 1's:

```python
@self.server.list_tools()
async def list_tools():
    return [
        # ...your existing 9 Tool(...) entries...
    ] + phase1_tools()          # ← add this
```

**Edit C — route the calls** in your `call_tool()` handler. Add this branch
near the top, before your existing if/elif chain:

```python
@self.server.call_tool()
async def call_tool(name, arguments):
    if name in PHASE1_NAMES:                     # ← add this block
        text = handle_phase1(name, arguments)
        return [TextContent(type="text", text=text)]
    # ...your existing tool handling...
```

`TextContent` is already imported in your server (your other tools return it).
That's the whole wiring.

---

## 3. New tools Hermes can now call

| Tool | What it does |
|---|---|
| `start_project` | Open/create a project from a treatment; sets it active |
| `set_visual_language` | Lock the look (palette, lensing, lighting, grade, framing) |
| `set_brand_guidelines` | Brand voice, typography, colors, do/don't rules |
| `add_inspiration` | Register an image/video/link reference |
| `add_knowledge` | Drop a script/brief/spec/research doc in the knowledge bank |
| `add_to_bible` | Set series info or add a recurring character |
| `import_episode` | Ingest an Episodo episode → knowledge bank + bible (linked) |
| `get_brain` | Readable digest of the whole project brain |

After `start_project`, the other tools default to that active project, so you
can just say "set the look to…", "add this reference", etc., without repeating
the project name.

---

## 4. Let the Writer use the brain (recommended, 3 lines)

The whole point is that generation reads from the brain. In your Writer agent,
before it builds its prompt, prepend the brain digest as context:

```python
from brain import Brain
brain_context = Brain.load(project).to_summary()
# include brain_context at the top of the Writer's system/user prompt
```

Same trick works for the Director (so the look/brand carry into shot prompts)
and later for the Reviewer (so it can check against the brand rules and bible).

---

## 5. Storage & config

- Brains persist as JSON, one per project, under the **brain dir**:
  default `./agentone_brain/`, or set `AGENT_ONE_BRAIN_DIR` to point elsewhere
  (e.g. your external drive). Set it once in the env that launches the server.
- Files: `<project>.brain.json` plus `_active.json` (tracks the open project).
- Everything is human-readable — you can open and hand-edit a brain file.

---

## 6. Agent Two

Identical. After Phase 0 forks the package to `agent_two`, drop these same two
files in, point `AGENT_ONE_BRAIN_DIR` at a **separate** brain dir so the two
systems' projects don't collide, and register `agent_two`'s server with Hermes
alongside Agent One.

---

## 7. Quick self-test

From the package dir:

```bash
python3 -c "import phase1_tools as P; \
print(P.handle_phase1('start_project', {'project':'demo','title':'Demo'})); \
print(P.handle_phase1('get_brain', {}))"
```

You should see the project open and a brain digest print. Done.
