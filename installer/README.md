# Packaging gate
No installer exists yet. Use the source setup in ../README.md.
For Phase 7 export the Godot project with matching Windows templates,
bundle the tested Python runtime and hash-locked dependencies with licenses,
exclude developer state and provider credentials, then validate installation,
upgrade, rollback and uninstall on a clean Windows account. Keep personal data
unless the user explicitly requests deletion.
