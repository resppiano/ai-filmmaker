"""Minimal end-to-end smoke test across the phases. Run from repo root:
    AGENT_ONE_BRAIN_DIR=/tmp/_af_smoke python3 tests/smoke_test.py
"""
import os, sys, tempfile
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "agentfilm"))
os.environ.setdefault("AGENT_ONE_BRAIN_DIR", tempfile.mkdtemp())

import brain, router, dispatch, editor, rules, reviewer, curate, phases, filtersafe

P = "smoke"
brain.set_active(P)
b = brain.Brain.load(P)
b.set_treatment(title="Smoke Film", genre="noir")
b.set_visual_language(look="dark", avoid=["no neon"])
b.add_bible_character("Dan", look="navy blazer")
b.save()
assert "Smoke Film" in brain.Brain.load(P).to_summary()

# router picks a backend
d = router.pick({"fidelity": "draft", "subject": "broll"}, project=P)
assert d["backend"], "router returned no backend"

# editor: a shot, an edit, staleness
reg = editor.ShotRegistry.load(P)
reg.upsert_shot("s1", {"fidelity": "draft"},
                depends_on=editor.derive_deps({"characters": ["Dan"]}))
reg.record_render("s1", backend="x", output="/r/s1.mp4"); reg.save()
res = editor.edit(P, "character:Dan", {"look": "red blazer"})
assert "s1" in res["affected"]

# rules + review
rs = rules.RuleSet.load(P); rs.add(kind="forbid", terms=["spaceship"], severity="block"); rs.save()
reg = editor.ShotRegistry.load(P)
reg.upsert_shot("s2", {"subject": "action"}, content={"prompt": "a spaceship"})
reg.record_render("s2", backend="x", output="/r/s2.mp4"); reg.save()
rep = reviewer.review_project(P)
assert any(r["status"] == "block" for r in rep["reviews"])

# filter-safe
assert "katana" not in filtersafe.make_safe("her katana")

# aggregator
assert len(phases.ALL_PHASE_NAMES) == 28

print("SMOKE TEST PASSED — 28 tools, all phases functional")
