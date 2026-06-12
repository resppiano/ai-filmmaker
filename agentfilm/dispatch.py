"""
dispatch.py — Agent One / Agent Two Phase 2: execute a routed shot.
================================================================================
The router decides WHICH backend; dispatch decides HOW to run it:

  • mode == "api"  and a renderer is registered for that backend
        → call your renderer(shot, decision) and return its result
  • mode == "handoff"  (Higgsfield/Martini) OR no renderer registered
        → return a HANDOFF packet: a clean spec you (via Hermes) render in that
          tool, then drop the file into the shared output path

This keeps the router decoupled from your actual tool code. In your Director,
register your existing render functions once at startup:

    import dispatch
    dispatch.register_renderer("comfyui_wan", my_comfyui_render_fn)
    dispatch.register_renderer("comfyui_image", my_comfyui_image_fn)
    dispatch.register_renderer("ltx_video", my_ltx_fn)
    # kling/heygen too, if you enable them in the registry

A renderer is any callable: fn(shot: dict, decision: dict) -> Any (e.g. a file
path). Stdlib only.
"""

from __future__ import annotations

from typing import Any, Callable, Optional

try:
    from .router import pick
except ImportError:
    from router import pick


RENDERERS: dict[str, Callable[[dict, dict], Any]] = {}


def register_renderer(backend: str, fn: Callable[[dict, dict], Any]) -> None:
    RENDERERS[backend] = fn


def _handoff_packet(shot: dict, decision: dict) -> dict:
    """A spec for a human/Hermes to render in a browser-only tool."""
    return {
        "status": "handoff",
        "backend": decision.get("backend"),
        "tier": decision.get("tier"),
        "media": decision.get("media"),
        "estimated_cost": decision.get("estimated_cost"),
        "shot": shot,
        "instructions": (
            f"Render this shot in {decision.get('backend')} "
            f"(~{decision.get('estimated_cost')} est). Match the project look, "
            f"then drop the output into the shared renders folder and continue."
        ),
        "reasoning": decision.get("reasoning"),
    }


def render_shot(shot: dict, project: Optional[str] = None,
                decision: Optional[dict] = None) -> dict:
    """
    Route (if needed) and execute one shot.
    Returns {"status": "rendered"|"handoff"|"blocked", ...}.
    """
    d = decision or pick(shot, project=project)

    if not d.get("eligible"):
        return {"status": "blocked", "reason": d.get("reasoning"),
                "suggestion": d.get("suggestion"), "decision": d}

    backend = d.get("backend")
    fn = RENDERERS.get(backend)

    if d.get("mode") == "api" and fn is not None:
        result = fn(shot, d)               # your existing tool does the work
        return {"status": "rendered", "backend": backend,
                "result": result, "decision": d}

    # handoff backend, or api backend with no renderer wired yet
    packet = _handoff_packet(shot, d)
    if d.get("mode") == "api" and fn is None:
        packet["instructions"] = (
            f"No renderer registered for '{backend}'. Wire it with "
            f"dispatch.register_renderer('{backend}', fn), or render manually."
        )
    return packet
