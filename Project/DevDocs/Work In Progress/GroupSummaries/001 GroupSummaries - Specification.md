# Group Summaries: feature spec

Status: DRAFT - ideas for discussion, not approved
TODO item: [D11, Group Summaries](../../../Tasks/TODO.md)
Owner: @Tim-P
Updated: 2026-12-01
Implementation plan: PENDING

## Overview / proposed changelog text

These are ideas for discussion, not shipped or approved behavior.

- **Compact group summaries.** Choose groups to show as a single header-only
  row on the Item Tracker or as a single value on the Currency Summary Panel.
  For example, show counts for stolen items, items to sell at a vendor, or
  items crafted by the current character.

## Open questions

| ID | Question | Blocking phase and why |
|---|---|---|
| Q1 | Should both summary options be offered, and can the same group use both? | Spec: agree feature scope and combinations. |
| Q2 | How are groups selected, positioned and removed for each panel? | Spec: agree the controls and user workflow. |
| Q3 | Which item locations contribute to each count, and how are they displayed? | Spec: define the meaning of the totals. The original TODO mentions "backpack/bag" and asks for the location split to be clarified. |
| Q4 | What should happen for empty, hidden, inactive, deleted or renamed groups? | Spec: define display and lifecycle behavior. |
| Q5 | Should tracker summary rows have a different background, and should the Currency Summary Panel be renamed? | Spec: visual design and naming remain open. |
| Q6 | How should summaries interact with panel visibility, grouping thresholds, profiles and reloads? | Spec: agree behavior and preservation. |

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).

## Scope and non-goals

- Explore a fixed, header-only Item Tracker row for any chosen group.
- Explore a fixed, single-value Currency Summary Panel entry for any chosen
  group.
- This work is separate from the smaller
  [Quieter Panels and Quick Controls](<../../Archive/QuieterPanelsAndQuickControls/001 QuieterPanelsAndQuickControls - Specification.md>)
  feature set.

## User experience and behavior

The tracker idea shows the existing group header information without child item
rows. A distinct background is a possibility, not a decision.

The currency-panel idea shows one value for the chosen group. Both ideas could
make useful counts visible without listing individual items; their controls,
location semantics and interaction remain open.

## Preservation and compatibility

Preserve existing groups, matching, tracking and panel preferences. Profile
ownership, saved-data representation and downgrade protection require assessment
before implementation.

## Acceptance criteria

Precise criteria are pending the scope and behavior decisions above. Acceptance
must verify the chosen summaries, count locations, updates, lifecycle and
preservation in both offline and in-game tests.

## Options and product decisions

| ID | Options and trade-offs | Recommendation | Agreed decision and evidence |
|---|---|---|---|
| D1 | Tracker header-only row, currency-panel value, or both. | Discuss. | Tim requested both ideas be moved to their own spec on 2026-12-01; behavior and scope remain pending. |

## Feasibility notes

The [Item Tracker](../../../../Tracking/ItemTrackerPanel.lua) already builds
group headers and totals. The
[Currency Summary Panel](../../../../Tracking/CurrencyPanel.lua) currently
builds entries for currencies and capacity, so group selection and updates
would need investigation. These observations are not an implementation plan.

## Independent spec review

Reviewer: PENDING
Reviewed document revision/source identity: PENDING

## Approvals and acceptance

- Product discussion agreement: PENDING
- Explicit spec approval: PENDING
- Feature acceptance: PENDING
- Actual acceptance evidence and disclosed limitations: PENDING

Spec approval does not authorize coding. Plan approval and a separate GO to code
remain required.
