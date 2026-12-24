---
name: godot-vrm-assets
description: >-
  Use this skill when working on the Godot 4 desktop client in desktop/, writing
  GDScript, building the 3D Japanese house or Liya character systems, or
  evaluating and importing 3D/VRM assets in assets/.
---

# Godot 4, Typed GDScript & VRM Asset Workflow

Follow these project rules and boundaries whenever modifying `desktop/` or `assets/`.

## Architecture Boundary

- **Godot presents the world; Python owns state.** See `docs/engineering.md` (ADR 2).
- Never connect Godot directly to SQLite, `agy`, or external AI APIs. Communicate exclusively through the authenticated local WebSocket protocol defined in `shared/protocol.md`.
- Preserve offline behavior: Liya's 3D world, animations, and deterministic life simulation must continue operating if the AI provider is unavailable (`docs/spec.md` §4).

## Godot & Typed GDScript Rules

- Target **Godot 4** (`desktop/project.godot`, `config_version=5`, `gl_compatibility` renderer unless benchmarked and updated in `docs/engineering.md`).
- **Always use typed GDScript** (`AGENTS.md`):
  - Explicitly annotate variables, parameters, and return types (e.g., `var speed: float = 1.5`, `func move_to(target: Vector3) -> void:`).
  - Avoid untyped `Variant` parameters or implicit dynamic typing.
- Keep deterministic animation, navigation, and routine activities local to Godot without consuming AI requests (`docs/spec.md` §4).

## Asset Licensing & Manifest Gate

Before downloading, modifying, or importing any 3D character (VRM/glTF), prop, or environment asset:

1. **Verify all requirements** from `docs/spec.md` §5–6 and `assets/manifest.md`:
   - Adult-presenting full-body anime character (for character assets).
   - Full skeletal rig, blend shapes, and facial expressions.
   - Explicit license terms allowing intended modification and redistribution.
2. **Record the asset in `assets/manifest.md`** with:
   - Source URL, Author, License/Terms, Modification permissions, and Redistribution permissions.
3. **Keep unreviewed assets out of Git** (`AGENTS.md`). Exclude or reject assets with personal-only or prohibited redistribution terms.

## Verification

- Confirm any new or edited `.gd` scripts use static type annotations throughout.
- Check `assets/manifest.md` is updated before adding any binary asset files under `assets/` or `desktop/`.
- If Python runtime or shared contract files were touched alongside Godot changes, run `python -m unittest discover -s tests -v` (see `README.md` for `PYTHONPATH` setup with `.local/ws.whl`).
