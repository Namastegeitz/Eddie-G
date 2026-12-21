# Moment Maker eval set

Saved good examples: one folder per example, holding the directive the agent
was given (`directive.md`) and the approved spec (`moment.json`). Only specs
that passed the Critic and Eddie go here (target: 10 to 30). Before each
release, rerun the agent on every directive, check each output with
`python3 tools/canopy_mind/check_moment.py` and the Critic's rubric, and block
the release if the pass rate drops.

Empty for now: the first three candidates wait in `quarantine/moments/`.
