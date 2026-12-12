# Harness plugin audit

December 12, 2026 · Working tree · [Marketplace](../.claude-plugin/marketplace.json)

**Keep the five packages and all 21 skills.** The packages group related work.
Each skill describes a process with a recognizable outcome. The most useful
changes are to separate decisions about the process from details about the
environment, and to test whether the process works in a fresh session.

This review covers the repository's own plugins, their supporting files, two
checkout-only skills and local installation metadata. It excludes third-party
plugin internals and private work content. Configuration shows what a harness
can load. It cannot establish which instructions a model followed.

## How to classify an instruction

Use the PR stack as a test. An agent can correctly target each PR at its
predecessor and still leave the host's stack field empty. That happened in the
Dossier trial. The failure points to several different responsibilities.

| Kind | Question | Example |
|---|---|---|
| Goal | What result did the user ask for? | Related changes can be reviewed and landed in order. |
| Skill | Which process did the user choose? | Split unrelated work, order dependencies, publish, then verify the relationships. |
| Guidance | Which trade-off needs judgment? | Decide whether two changes can stand alone. |
| Knowledge | Where can the current answer be checked? | The host's PR bases, stack membership and current tool help. |
| Memory | Which prior experience is worth checking again? | A previous chain had correct bases but no registered stack. |
| Tool | What performs the operation? | A host client can link existing PRs. Discover its syntax at use time. |
| Rule | Which invariant can a machine check? | On a host with explicit stacks, compare expected membership **and order** with the saved result. |
| Hook | When should something run? | Session start can advertise local recall. The reminder alone cannot enforce review. |
| Evaluation | Would the agent catch a realistic mistake? | Present correct bases with missing membership and see if the agent reports incomplete work. |

A rule is enforceable only where a failing check can actually stop the operation.
A script can check a property without being wired into that path. See the
[hook audit](hook-audit.md) for existing registrations and proposed checks.
A mandatory human approval can remain part of a process even when a tool
cannot determine whether the underlying judgment was sound.

## Inventory by process

The middle column is the part to preserve when replacing tools. The last
column assigns supporting responsibilities. Suggested checks are proposals
unless an existing file or runner is identified.

### Planning · 7

| Skill | Process to preserve | Supporting responsibility |
|---|---|---|
| [scout](../plugins/planning/skills/scout/SKILL.md) | Elicit personal constraints, find ideas and challenge their viability. | Current market evidence belongs in cited research. Judging fit remains guidance. |
| [vision](../plugins/planning/skills/vision/SKILL.md) | Evaluate a product direction and establish what the initiative should achieve. | Product decisions live in the team record. Tracker fields belong in the project copy. |
| [grill](../plugins/planning/skills/grill/SKILL.md) | Investigate facts before asking the user to settle choices. | The interview sequence is intentional. Widgets and scratch files are presentation and storage choices. |
| [shape](../plugins/planning/skills/shape/SKILL.md) | Turn settled requirements into a draft spec, testing seams and milestones. | A tree validator checks structure. A person approves scope. Existing scenario evaluations exercise the workflow. |
| [refine](../plugins/planning/skills/refine/SKILL.md) | Challenge a draft until blockers are resolved or risks explicitly accepted. | Draft history is temporary state. Confidence and risk acceptance require judgment. |
| [tickets](../plugins/planning/skills/tickets/SKILL.md) | Cut approved work into independently verifiable slices. | Validate dependencies mechanically. Keep field mappings and write commands in the project. |
| [triage](../plugins/planning/skills/triage/SKILL.md) | Assess readiness, ownership and the next action. | Read the team's current states. Validate allowed transitions separately from deciding readiness. |

### Engineering · 7

| Skill | Process to preserve | Supporting responsibility |
|---|---|---|
| [blast-radius](../plugins/engineering/skills/blast-radius/SKILL.md) | Trace consequences beyond the diff and substantiate each risk. | Search tools collect evidence. Reviewers judge reach and severity. |
| [break-it](../plugins/engineering/skills/break-it/SKILL.md) | Exercise unexpected user behavior and report reproducible failures. | A browser is a tool. Test isolation and destination controls belong in the execution environment. |
| [commit](../plugins/engineering/skills/commit/SKILL.md) | Separate changes into atomic commits and honor the selected push mode. | Git performs the work. Branch protections and checks enforce allowed operations. |
| [create-pr](../plugins/engineering/skills/create-pr/SKILL.md) | Choose boundaries, review, verify, publish and confirm the hosted result. | Keep stack semantics in the process. Discover host commands. Body and media checks cannot establish remote state. |
| [implement](../plugins/engineering/skills/implement/SKILL.md) | Verify readiness, build tested slices and stop at the requested milestone. | The stop gate is a project hook template. Worker limits and invocation syntax depend on the harness. |
| [review-loop](../plugins/engineering/skills/review-loop/SKILL.md) | Verify, review, simplify and repeat until a clean round changes nothing. | Test preservation detects changed assertions. A reviewer decides whether the behavior should change. |
| [cleanup](../plugins/engineering/skills/cleanup/SKILL.md) | Inventory session-owned resources and establish which can be removed. | Ownership and current resource IDs are live facts. Recheck them immediately before deletion. |

### Knowledge · 3

| Skill | Process to preserve | Supporting responsibility |
|---|---|---|
| [recall](../plugins/knowledge/skills/recall/SKILL.md) | Reconstruct a dated account of recent work and the next step. | Sessions, shared updates and Git are evidence. Keep the brief temporary. |
| [dossier](../plugins/knowledge/skills/dossier/SKILL.md) | Select evidence, review experiences, trace decisions and maintain research. | The optional CLI stores local experience. Company documents supply shared context. The decision log owns accepted rationale. |
| [hone](../plugins/knowledge/skills/hone/SKILL.md) | Diagnose repeated mistakes, propose an intervention and obtain acceptance. | A correction is evidence. Route the accepted fix to code, tests, tooling, process or guidance using the [existing method](../plugins/knowledge/skills/hone/references/layers.md). |

### Design and visual · 4

| Skill | Process to preserve | Supporting responsibility |
|---|---|---|
| [microinteraction](../plugins/design/skills/microinteraction/SKILL.md) | Inspect interaction points, preview candidates and stop for selection. | Motion vocabulary is reference knowledge. The preview renderer is replaceable. |
| [ui-polish](../plugins/design/skills/ui-polish/SKILL.md) | Compare with the intended design and implement only selected fixes. | Geometry and contrast can be measured. Visual hierarchy and approval need review. |
| [launch-video](../plugins/design/skills/launch-video/SKILL.md) | Approve the storyboard, produce the master, review variants and hand over the kit. | Renderer, playback app, voice models and export scripts are production tools. Validate deliverable properties at export. |
| [painting-craft](../plugins/visual/skills/painting-craft/SKILL.md) | Research references, plan values and scale, study key elements, compose and inspect. | Recipes and anatomy are reference knowledge. Taste informs critique. Worker selection belongs to the harness. |

The two checkout-only skills are also processes. [run-dotfiles](../.claude/skills/run-dotfiles/SKILL.md)
selects marketplace checks. [verify](../.claude/skills/verify/SKILL.md) maps
a diff to evidence. Their drivers are tools, and their scope belongs here.

## Initial findings in priority order

1. **Check which version is being evaluated.** The source includes the optional
   CLI and company-document paths. A cached Knowledge package inspected during
   this audit lacked both. A startup reminder can coexist with an old skill.
   Before comparing harnesses, check which skill file resolves in a fresh session.
   Test a document-only request without the CLI and a local recall with it.
   The first should cite dated sources without initiating log setup. The second
   should exclude pending observations.
2. **Give Recall and Dossier distinct starting questions.** Both currently claim
   team catch-ups. Use Recall to answer “What changed since Monday?” Use Dossier
   for “Which decision still stands?” or “Is this lesson worth keeping?”
   A mixed brief can use both. Test a meeting proposal later rejected in the
   decision log and a merged change still awaiting rollout. A good response
   separates proposal, decision, implementation and release. Keep restricted
   material in the authorized source.
3. **Check the outcome of stacking.** The [stacking reference](../plugins/engineering/skills/create-pr/references/stacking.md)
   treats the PR base as the shared record. Check explicit membership where
   supported. On a host without that feature, check only the dependency chain.
   Keep command syntax in tool discovery and prior experience in local memory.
   Test both hosts and a missing member before adding a blocking check.
4. **Preserve approval and stop points across tools.** Start with launch-video's
   named rendering and playback dependencies and implement's [worker setup](../plugins/engineering/skills/implement/references/orchestrate.md).
   Exercise an alternate renderer and a harness without parallel workers.
   Preserve storyboard approval, evidence and requested stop points. Surface
   any unsupported step explicitly. Do not silently drop review.
5. **Check shared copies for drift before consolidating them.** Four planning
   skills ship identical tree validators and top-down guidance. The engineering
   pairs share identical stacking references and test-preservation scripts.
   Portable standalone project copies explain the duplication. The existing
   [copy check](../scripts/check_skill_refs.py) already protects ten groups. A runtime dependency
   on a sibling plugin would break independent installation.

## Evidence and limits

- The [manifest](../.claude-plugin/marketplace.json) lists five packages.
  Three of 21 entries request explicit invocation through their metadata
  (implement, microinteraction and ui-polish). This is a routing preference.
- The repository ships hook templates for implement, review-loop and Dossier.
  [Home Manager](../home/home.nix) separately registers the Dossier reminder
  and guidance check. A template in a package proves no live enforcement.
- Before the changes, the only tracked skill scenarios using the `evals/*/case.yaml` convention
  were the three under [shape](../plugins/planning/skills/shape/evals).
  Script unit tests and prompt scenarios answer different questions.

## Trial results

The initial inventory above predates the trial. The following observations are
from the revised working tree. No private project documents were used as fixtures.

| Question | Evidence | Limit |
|---|---|---|
| Are the same skills installed? | The [local audit](../scripts/audit_skill_installs.py) compared the runtime files of all 21 skills in four user profiles. All matched after updating both marketplace profiles. Both fresh sessions discovered Knowledge 1.3.0. The other clients listed all 21 paths or returned the three intended roles. | Project overrides and already-running sessions may differ. A catalog listing can show an older release than a session loads. |
| Can the model choose a role? | One tools-disabled classification run went from 3/5 to 5/5 on the requests below. Team updates previously went to Dossier and dreaming to Hone. | One sample per revision using only the three descriptions. No inference about long-term performance. |
| Can it handle the edge cases? | Added 11 prompt cases across eight skills. A text simulation supplied the relevant skill bodies and grouped prompts by package. It caught “helped” becoming “fixed”. The repeat retained uncertainty. | Simulated answers cannot prove tool use, approval or access controls. No end-to-end score was assigned. |
| Does the stack check catch the original failure? | Correct bases with absent, partial or reordered membership failed. The real three-PR stack passed after reading its bases and ordered members separately. | The caller must distinguish unsupported stacks from incomplete evidence. |
| Can a review change local memory? | The [dream command](../dossier/README.md) returned two reviewed records, no pending notes and an unchanged history digest. Fixtures covered duplicate text, conflicting text, retired and expired notes. | The command groups exact text. The agent compares meaning and evidence. Changes still require a separate command. |

### Repeat the trial

1. Run `python3 -I scripts/audit_skill_installs.py` on the machine under test.
   Verify the active session too. A registry entry alone cannot show whether
   the client dispatched its startup hook.
2. In a fresh session with tools disabled, provide only the names and descriptions
   of the three knowledge skills. Request one primary skill per line. Keep the
   order and model constant when comparing revisions.

   | Request | Expected |
   |---|---|
   | What changed in the team rollout plan since Monday? Documents only. | recall |
   | Which decision still stands? | dossier |
   | Review local memory for stale notes. | dossier |
   | Diagnose repeated corrections to our process. | hone |
   | Dream on our local observations without changing them. | dossier |

3. For changes that need judgment, pick a relevant `evals/*/review.md` and
   compare an existing trace with its criteria. Use the adjacent prompt only
   when fresh evidence is necessary, in an isolated workspace without live
   write access. Model runs are optional and consume tokens. No second model
   grades the result. Report missing evidence separately.
4. Run `python3 -I scripts/check_evals.py` to check the manual fixtures and
   exercise a real CLI in temporary repositories without a model. The separate
   `graders unchanged` workflow compares filenames and uses no model.
5. Run `python3 -I scripts/check_skill_refs.py` for the 11 shared groups,
   `python3 -I plugins/engineering/skills/create-pr/scripts/test_check_stack.py`
   for hosted comparisons and `(cd dossier && go test ./... && go vet ./...)`
   for the CLI. [Stacking instructions](../plugins/engineering/skills/create-pr/references/stacking.md)
   describe the normalized input. No hook automatically blocks publication.
