---
name: launch-video
description: >
  This skill should be used for launch videos, trailers, teasers, social ads, reels, captions,
  thumbnails, voiceovers, or a flat or robotic promo. Produces platform variants from a site or
  brief.
---

# Launch video

Failures, cheap to prevent early and costly late: flat motion (one fade curve), a voice that
gives itself away, off-message copy, broken frames, and a video with nowhere to go (no covers,
captions or post copy; files left in scratch).

Skip a step only when it does not apply, and say so. Scripts: `scripts/`; each prints its usage with
`--help` (the Python ones inside the env `references/models.md` names).

Use the available production tools. The named recipes below are examples.
Check that an alternative can export the requested formats before committing
to it. Report missing capabilities. Keep approval and review steps in every tool.

1. Rules, brief, capture and storyboard per `references/brief.md`. Get the storyboard approved.
2. Build the master. Example in `references/hyperframes.md`. Lint, snapshot, look at each.
3. Voice per `references/voice.md`; retime the film to it.
4. Music per `references/music.md`; models per `references/models.md`.
5. Render and review per `references/review.md`; play the actual exports in an available player.
6. Adapt to the requested formats and inspect each crop.
7. Launch kit per `references/launch-kit.md`.
8. Clean up models and scratch only after approval; say what went.
9. Before each handover, check every shape against `references/review.md`.
