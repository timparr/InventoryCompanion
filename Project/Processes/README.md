# Project processes

Before starting a task, check this folder for an applicable process and follow
its discussion, review, and approval gates. If no process applies, follow
[AGENTS.md](../../AGENTS.md); do not invent additional approval gates.

| Task | Process |
|---|---|
| Select a TODO item, specify a feature/change, plan, implement, review, and accept it | [Feature development](FeatureDevelopment.md) |
| Prepare, review, test, package, publish, and close out a release | [Release](Release.md) |

Feature completion does not authorize release work. Release approval does not
approve unrelated product or implementation changes.

## Review findings

For any review, verify a suspected finding before acting. Fix a confirmed
issue without stopping when the correction is obvious and needs no decision;
record the finding and fix, run relevant checks, and repeat the appropriate
review of the change. Stop for Tim if there is disagreement, uncertainty, or a
product, design, scope, or other decision to make. Do not silently change agreed
behavior or bypass independent-review, acceptance, staging, or publication
gates. Present the review results and fixes at the applicable approval gate.
Tim may overrule a review finding or recommendation. Record the finding,
Tim's decision and rationale, and the actual evidence. Warn about the
consequences before asking for the decision. An explicit acceptance resolves
the finding for the review gate without claiming the issue was fixed or an
unperformed check was passed. Review decisions do not replace the applicable
acceptance, staging, or publication approvals.

## Documents and templates

- [Feature-spec template](Templates/FeatureSpec.md) and
  [implementation-plan template](Templates/ImplementationPlan.md): copy into
  a shared `DevDocs\Work In Progress\<Feature>` folder using the numbered filenames
  in the [feature development process](FeatureDevelopment.md).
- [Post-implementation wash-up template](Templates/PostImplementationWashUp.md):
  use one wash-up per feature, with remaining work first and an issue record
  for each fix.
- [Legacy feature specifications](../DevDocs/FeatureSpecs) remain in their
  existing locations until their work is reorganized or archived.
  [Legacy implementation plans](../DevDocs/Archive/Plans) are now archived.
- [Release-review template](Templates/ReleaseReview.md): copy into
  [Publishing/Current release](<../Publishing/Current release>) as
  `ReleaseReview.md`, following the release process.
- [Release reviewer reference](References/ReleaseReview.md): review navigation,
  coverage, and evidence-discovery guidance.
- [Setting up in-game tests](References/InGameTests.md): temporary investigation
  controls, Debug Key behavior and test safety.
- [ESOUI formatting reference](References/ESOUIFormatting.md): publishing text
  conventions.
- [Master TODO](../Tasks/TODO.md): active work and optional ideas.
- [Proposals](../Tasks/Proposals): unapproved design discussion.
- [DevDocs/Archive](../DevDocs/Archive): completed plans, decisions, investigations,
  and dated evidence. Historical documents are reference material, not templates
  to copy with their old approvals or test results.
- Main process checklists live together here; reusable document templates live
  in Templates, and supporting guidance lives in References.
- Scripts, publishing source documents, illustrations, working release files,
  and final ZIPs stay in [Publishing](../Publishing).

The templates use the
[item-tracker row-options spec](../DevDocs/Archive/ItemTracker/RowOptionsSpecification.md)
and [implementation record](../DevDocs/Archive/ItemTracker/RowOptionsImplementation.md)
as structural examples, not as current requirements. When copying a template,
replace all placeholders and rebase its relative links for the destination.
