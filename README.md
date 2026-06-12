# AI Filmmaker

Autonomous AI-film production orchestration for a two-machine, dual-GPU setup —
commanded by the **Hermes** agent over MCP. A self-hosted system that gives you a
persistent project "brain," automatic per-shot model selection, surgical
multi-shot editing, built-in review, and a thin variant/curation hand-off.

Built as a clone of InVideo's *Agent One* concept, adapted to local hardware.

---

## What it is

You bring a story; the system remembers everything about it (characters, look,
brand, series continuity), routes each shot to the best render backend
automatically, lets you change one thing and re-render only what's affected, and
reviews every shot against your rules before it ships.

It runs as an **MCP server** that Hermes commands. Two instances:

- **Agent One** — RTX 7900 XTX box (`10.0.1.222`): heavy video renders locally.
- **Agent Two** — RTX 3060 box (`10.0.1.17`): heavy video goes to RunPod; stills
  stay local. Identical code — only `model_registry.yaml` differs.

The two machines run independently; they don't talk to each other. Each has its
own Hermes driving its own local server.

---

## Architecture — two modes, one core

```
              SHARED CORE  (this repo)
  brain · router · editor · reviewer · curate · filtersafe · templates · registry
        │                                        │
        ▼                                        ▼
  MANUAL MODE                              AUTOPILOT
  (separate skill — director's chair)      Agent One / Two (here)
  human-driven, volume + curation          Hermes-commanded, autonomous
```

This repo is the **autopilot**. A separate manual-mode filmmaking skill (the
Theoretically Media pipeline) is the director's-chair companion; they share
conventions but are not merged. Curation is a human act and lives there.

---

## Repo layout

```
agentfilm/        the package — 15 modules (the 5 phases + libraries)
registries/       model_registry.one.yaml (local WAN) / .two.yaml (RunPod)
install/          install_agent.sh + INSTALL.md + Hermes registration template
tools/            fork_agent_two.sh (create Agent Two from Agent One)
docs/             roadmaps, per-phase integration guides, handoff, harvest notes
```

## The phases (all built + tested)

| Phase | Module(s) | What it does |
|---|---|---|
| 1 | `brain.py` | Persistent project brain: treatment, visual language, brand, knowledge bank, series bible |
| 2 | `router.py` `dispatch.py` | Auto per-shot model selection (tier/budget) + render or handoff |
| 3 | `editor.py` | Multi-shot editing: change one thing, re-render only affected shots |
| 4 | `rules.py` `reviewer.py` | Typed rules + review agent (rules + continuity + pluggable vision) |
| 5 | `curate.py` | Thin variants + human hero-pick + scene grouping |
| — | `filtersafe.py` `director_templates.py` | Filter-safe language + the 3 prompt templates |
| — | `phases.py` | One aggregator wiring all phase tools into mcp_server.py |

28 MCP tools total.

---

## Install

See **[install/INSTALL.md](install/INSTALL.md)**. Short version, on each machine:

```bash
# Agent One (7900 box)
install/install_agent.sh --machine one --dest /path/to/agent_one --brain /path/to/agent_one_brain
# Agent Two (3060 box)
install/install_agent.sh --machine two --dest /path/to/agent_two --brain /path/to/agent_two_brain
```

Then add 3 lines to your `mcp_server.py` (via `phases.py`), register with Hermes,
and smoke-test with `agent_one.list_models`.

**Requirements:** Python 3.10+, PyYAML (installer handles it), the `mcp` package,
and your existing base agent package (`mcp_server.py` + agents). API keys: only
OpenRouter (Hermes) and RunPod (Agent Two) to start — online generators run in
handoff mode with no keys.

---

## Status

All five phases plus the harvested craft layer are built and tested in isolation.
Remaining work is wiring into the live `mcp_server.py`/Director and the optional
hooks (RunPod renderer, vision checker, auto-fixer). See `docs/HANDOFF.md`.

## Credits

Filter-safe language methodology and the prompt-template structure are adapted
(not copied) from **Tim Simmons / Theoretically Media**'s AI Film Production
Pipeline. See `docs/HARVEST_INTEGRATION.md`.

## License

MIT — see `LICENSE`.
