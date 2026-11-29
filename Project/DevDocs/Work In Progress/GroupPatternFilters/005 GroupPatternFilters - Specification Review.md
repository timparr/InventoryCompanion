# Additional Group Filters: independent specification review

Status: REVIEWED - no remaining spec findings; author approval and spike pending
Date: 2026-11-29
Reviewer: Copilot, independent read-only review by `spec-review` agent
Source baseline: `e6d71f68145bacb7fa12585b099e632f21f892b7` on `main`

Reviewed documents and SHA-256:

- [001 Specification](<001 GroupPatternFilters - Specification.md>):
  `156EA17491C1040417D581FC0CBC693D3DCCB76CD8B5046EAEA96838B9205149`
- [002 Implementation Plan](<002 GroupPatternFilters - Implementation Plan.md>):
  `5942C0172AC5AFA31A04DC0661E87C4583D4F96BC6019BE7915A48876BC884F0`
- [003 Local Feasibility Research](<003 GroupPatternFilters - Local Feasibility Research.md>):
  `C3030094BADF1C6B87DAACA27FF5D6507A460BD7876DE198DBFB24BDD7C39611`

The [004 feasibility spike](<004 GroupPatternFilters - Feasibility Spike.md>)
was created after the reviewed documents were submitted and was not part of this
review.

## Findings

1. **Unknown facts and unavailable capabilities: WITHDRAWN as a spec finding.**
   Tim clarified on 2026-11-29 that this is an existing general concern, not a
   problem unique to this spec. Preserve existing behavior for existing
   conditions; investigating external fact availability and non-broadening
   behavior for the new filters remains technical work in spike S5-S6. No
   group-wide redesign or new product decision is implied.
2. **Cross-item readiness design: OPEN for the implementation plan.** Per-item
   matching alone does not describe the required aggregate across available
   storage or how changes invalidate a different writ's result. Spike S3-S5
   investigates the evidence needed for that design; complete the plan and
   review it before plan approval.

## Investigation-dependent clarifications

- Identify which storage contexts ESO actually makes available and how their
  lifecycle is observed. The agreed behavior is to use current inventory and
  currently accessible bank or storage, not inaccessible cached contents.
- Verify which sealed-writ requirements can be read independently for every
  craft. If the agreed scope is not implementable, bring the limitation to Tim
  rather than silently narrowing it.

## Review outcome and next step

The reviewer found the agreed independent writ checks, exclusion of accepted
quests, 42 alliance IDs, Include OR / Exclude veto, and saved-schema safeguards
represented in the reviewed draft. This is not spec approval.

On focused re-review, the same independent reviewer identified one wording issue:
the unqualified unknown-Exclude rule could imply a change to existing marker
behavior. The spec now scopes that rule to new filters and explicitly preserves
marker behavior. The re-reviewed spec SHA-256 before this correction was
`15D4EC98373234F53ADC9F483893B441191FF1DBE4106D4B718325F276BB36E4`;
the spike SHA-256 was
`51D0F31C89EE0684961625DB4608BBF2FDDB2CBE394149ACB221CD202E214F75`.
The reviewer found no other spec-blocking issues.

The independent reviewer re-reviewed the corrected wording and found no
remaining material spec defect in it. The final reviewed spec SHA-256 was
`E0DE812D1F518946D00C23E58F905FE20D3E6D0E2957D8C4428BBD90CC0B309E`.
The clarification preserves existing marker behavior; it does not imply a
change to supported-bag handling. The review does not itself approve the spec.

Run the separately approved spike and resolve the plan finding before finalizing
the implementation plan.
