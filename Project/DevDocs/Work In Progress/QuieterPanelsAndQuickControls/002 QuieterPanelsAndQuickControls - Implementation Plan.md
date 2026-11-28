# Quieter Panels and Quick Controls: implementation plan

Status: PROVISIONAL - not approved; coding not authorized
TODO items: [C1, D5, F8, F15, F17 and F18](../../../Tasks/TODO.md)
Spec: [001 QuieterPanelsAndQuickControls - Specification.md](<001 QuieterPanelsAndQuickControls - Specification.md>) (draft, not approved)
Owner: @Tim-P
Updated: 2026-11-28
Inspected source baseline: local `main`, `e81c097c`; existing README/TODO edits
are unrelated working changes and must be preserved.

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).
This plan describes proposed implementation contracts, not completed changes.

C1 and D5 are provisionally included at the author's request and may be removed
during spec discussion. Their tasks remain conditional on resolving product
questions and inspecting the selected implementation paths. Other shortlist
entries remain outside scope.

## Open questions

| ID | Question | What is needed to resolve it |
|---|---|---|
| Q1 | What exact new default matrix and startup/profile behavior should be implemented? | **Behavior decision:** resolve spec Q1-Q2 before freezing migration or tracker contracts. |
| Q2 | What visibility controls and settings-preview behavior are wanted? | **Behavior decision:** resolve spec Q3, then trace the chosen restore route and preview exception. |
| Q3 | Which diagnostic routines and output/copy controls belong here? | **Behavior decision:** resolve spec Q4; do not add a generic script runner. |
| Q4 | How should pending first placement be represented and completed for late-enabled panels or insufficient viewport space? | **Investigation:** establish size readiness and reuse feasibility for existing geometry helpers; **behavior decision:** resolve spec Q5 before committing placement policy. |
| Q5 | How do supported schema-15 readers reject the proposed schema, and how can old effective sparse defaults be preserved? | **Investigation:** inspect the schema-15 boundary and profile-copy/reset contracts; add an isolated previous-reader fixture and prove rejection before in-game changes. |
| Q6 | Which toolbar actions and all-bank data flow are required? | **Behavior decision:** resolve spec Q6; **Investigation:** trace tracker location filtering and existing action handlers before choosing shared setters or a runtime mode. |
| Q7 | How should global visibility interact with individual settings, scene preview and restoration? | **Behavior decision:** resolve spec Q7; **Investigation:** trace all panel refresh/visibility writers and the chosen independent restore endpoint. |

## Current implementation and prior art

- [Core/Constants.lua](../../../../Core/Constants.lua) declares built-in rule
  display defaults and `defaultsAccount.PanelSettings`: Tracker at (50, 50),
  Currency at (50, 150), empty tracker entries shown.
- [Banking/ProgressBarResources.lua](../../../../Banking/ProgressBarResources.lua)
  supplies capacity offsets (50, 90)/(50, 130), capped currency bars from (50, 170),
  and prepares missing bar layouts in `InitializeProgressBarResources`.
- [Tracking/ItemDatabase.lua](../../../../Tracking/ItemDatabase.lua):
  `ResolveItemDisplay` resolves legacy versus explicit chat/HUD flags;
  `PrepareSavedVariables` validates/migrates profiles before ZOS constructors;
  `GetSettingsProfile` selects profile ownership; `SavePanelLayout` saves normal
  or character-indexed scene positions; `RefreshProfileSettings` refreshes bars,
  currency, tracker and `PanelLayout.OnProfileChanged`.
  Built-in overrides are sparse and normalized against defaults, so changing
  constants alone would change existing users' inherited choices.
- [Tracking/PanelLayout.lua](../../../../Tracking/PanelLayout.lua):
  `RegisterPanel` reads a prepared normal layout; `EnterContext` applies saved
  coordinates directly in normal context and corrects collisions in supported
  scenes. `CompleteInitialization` runs after panel creation. `NormalVisible`
  and `UpdateVisibility` centrally decide visibility, including a gamepad
  currency-settings preview exception.
- [Tracking/ItemTrackerPanel.lua](../../../../Tracking/ItemTrackerPanel.lua):
  `PopulateBaseRow` saves expansion through `SetRuleFlag`;
  `ChooseLayout` combines preferred expansion, previous layout and row budget.
  Its right-click menu already offers show/hide-empty.
- [Tracking/CurrencyPanel.lua](../../../../Tracking/CurrencyPanel.lua):
  `GetCurrencyPanelSettingsControls` owns resource settings;
  `RefreshCurrencyPanel` sets hidden state based on eligible entries;
  `InitCurrencyPanel` registers layout and mouse handlers.
- [Core/Settings.lua](../../../../Core/Settings.lua) constructs the Debugging
  LAM submenu and confirmed FCO test-group buttons.
  [Core/Init.lua](../../../../Core/Init.lua) `Debug` calls
  `RunTests("verbose copy autocategory")`; initialization creates bars, tracker,
  currency and settings before `PanelLayout.CompleteInitialization`.

## Technical options and decisions

| ID | Alternatives and trade-offs | Recommendation | Agreed choice and evidence |
|---|---|---|---|
| D1 | Change defaults directly or snapshot old effective choices during migration. | Preserve old effective values before changing defaults; direct constant replacement is unsafe. | PENDING exact matrix and migration assessment. |
| D2 | Save collapsed flags or overlay startup expansion in tracker runtime state. | Runtime overlay integrated with `ChooseLayout`, not saved-rule mutation. | PENDING spec Q2. |
| D3 | Hide only in rendering or gate all central visibility decisions. | One currency master predicate used by renderer/layout; keep notification demand independent. | PENDING spec Q3. |
| D4 | Fixed offsets or measured one-time placement. | Existing PanelLayout ownership with explicit pending placement; do not infer newness from coordinates. | PENDING size/overflow investigation. |
| D5 | New debug window/module or existing LAM buttons. | Extend the existing Debugging submenu; reuse `Debug`/agreed entry points. | PENDING exact button list. |
| D6 | Separate toolbar preferences versus shared existing action state. | Reuse empty-item state; decide all-bank representation only after its semantics are agreed. | PENDING spec Q6 and implementation trace. |
| D7 | Global saved master flag versus runtime visibility override. | Central session override in PanelLayout, combined with individual eligibility. | PENDING spec Q7 and visibility trace. |

## SavedVariables changes and migration

Current schema is 15. Proposed additions below are provisional, not an approved
representation:

```lua
PanelSettings = {
    Tracker = { startCategoriesCollapsed = false },
    Currency = { showCurrencyPanel = true },
}
```

Both fields follow existing profile ownership. First-placement provenance may
require an additional panel field; its shape is PENDING Q4. No saved runtime
expansion overlay is proposed.
The recommended session-only global hide adds no saved field. Toolbar empty-item
control reuses its existing field. Any stored all-bank or global-hide preference
requires separate representation/migration assessment after Q6-Q7 are resolved.

A schema bump is required before adding fields older builds cannot preserve.
Proposed next schema: 16, subject to checking that it remains available when
coding starts. Synchronize schema declarations and boundary tests, not addon
release versions as part of drafting.

Migration must:

1. Validate and stage every account/character profile before ZOS constructors,
   preserving unrelated values and not mutating live data on failure.
2. Resolve schema-15 effective built-in show/notify/expansion values using the
   old defaults before new constants are applied; retain necessary explicit
   overrides against the new defaults. Preserve separate chat/HUD choices.
3. Default the startup option off and currency master on for existing profiles.
   Preserve all existing normal/scene positions, even those matching old defaults.
4. Apply new quieter defaults and placement eligibility only to genuinely new
   profiles/panels under the agreed boundary contract. Profile copies retain
   source choices rather than looking like fresh installations.
5. Prove schema-15 readers reject schema-16 data unchanged. Existing schema-14
   fixtures are not a substitute for the immediately previous reader.

Actual migration structure, missing-field policy and previous-reader evidence:
PENDING Q5. No saved file or schema version is changed by these documents.

## Data, compatibility, and failure contracts

- Validate external saved fields once at load/import: booleans for settings,
  known placement-state shape and finite coordinates. Report malformed input;
  preserve unrelated data and stop before partial migration.
- Internal panel records/functions are required contracts, not fallback tables.
  Pending size readiness must be an explicit lifecycle condition, not a broad
  catch, arbitrary timer, or silently assumed dimensions.
- Currency master visibility does not disable notifications, resource bars or
  integration matching. Audit event-demand predicates separately from visibility.
- Preserve scene placement, snapping and input-mode behavior except the explicitly
  agreed master/preview policy.
- No new addon dependency, manifest file, transfer action or runtime DEV flag is
  currently proposed. Continue Lua 5.1 and existing report storage.

## Implementation tasks

### Task 1: Prepare schema and quieter defaults safely

- Depends on: approved default matrix and data design; no other code task.
- Spec coverage: AC1, AC3, AC7.
- Modify `PrepareSavedVariables`, panel validation/default preparation and
  rule-default preservation in [Tracking/ItemDatabase.lua](../../../../Tracking/ItemDatabase.lua).
  Update [Core/Constants.lua](../../../../Core/Constants.lua) and schema value
  in [Core/Init.lua](../../../../Core/Init.lua) only after migration is defined.
- Contract: the boundary stages all profiles under the new schema, preserves old
  effective values, and establishes typed options and placement provenance.
  New-profile initialization consumes the approved defaults; profile copy/import
  uses the same validation and preserves source choices.
- Wiring: retain `Initialize -> PrepareSavedVariables -> ZO_SavedVars` order.
  Check `SetUseCharacterItemList`, `CopyProfile`, `RefreshProfileSettings`, and
  reset paths for the new fields; no repeated consumer nil-guards.
- Verify with focused additions to
  [SavedVariablesTests.lua](../../../Tests/SavedVariablesTests.lua) and existing
  rule/default tests, including old inherited choices and unchanged coordinates.

### Task 2: Place genuinely new panels using measured dimensions

- Depends on: Task 1 placement provenance; spec Q5 and plan Q4 resolved.
- Spec coverage: AC2, AC3.
- Modify `RegisterPanel`, `CompleteInitialization` and `OnProfileChanged` in
  [Tracking/PanelLayout.lua](../../../../Tracking/PanelLayout.lua).
  Proposed new local `PlaceInitialPanels` receives the active profile, ordered
  eligible controls, measured rectangles and viewport; calculates the agreed
  layout and saves only newly eligible positions through `SavePanelLayout`.
- Trace dimension finalization in `InitItemTrackerPanel`, `RefreshItemTrackerPanel`,
  `InitCurrencyPanel`, `RefreshCurrencyPanel` and resource-bar creation.
  Wire placement after sizes are ready and before initial final visibility.
  Hook late enablement only through the agreed explicit placement state.
- Reuse geometry helpers where their contracts fit; do not run scene obstacle
  displacement as an unexamined first-run substitute.
- No reflow of saved panels on routine refreshes or viewport changes. Placement
  completion must not leave a partial saved arrangement on validation failure.
- Verify variable heights, disabled/late-enabled controls, saved/default-equal
  coordinates and overflow policy in
  [PanelLayoutTests.lua](../../../Tests/PanelLayoutTests.lua).

### Task 3: Add startup collapse without changing saved expansion

- Depends on: Task 1 typed setting; approved startup/profile boundaries.
- Spec coverage: AC4.
- Proposed `InitializeTrackerStartupExpansion` in
  [Tracking/ItemTrackerPanel.lua](../../../../Tracking/ItemTrackerPanel.lua) prepares
  a per-profile session override before first tracker rendering.
  Modify `ChooseLayout` to consume it as an initial preference and retain manual
  changes through normal refreshes.
- Modify `PopulateBaseRow` click wiring so manual expansion clears that group's
  startup override and retains existing `SetRuleFlag` semantics. Cover the
  diagnostic layout path that also calls `ChooseLayout`.
- `InitItemTrackerPanel` starts the session state. Wire `RefreshProfileSettings`
  only according to the agreed Q2 profile-switch policy; scene entry must not
  reinitialize it. Reload creates a new session.
- Add the setting in [Core/Settings.lua](../../../../Core/Settings.lua).
  Verify startup/manual/refresh/disabled cases and saved-flag preservation in
  [TrackerPanelTests.lua](../../../Tests/TrackerPanelTests.lua).

### Task 4: Add currency master visibility and a restore route

- Depends on: Task 1 typed setting; approved controls/preview policy.
- Spec coverage: AC5.
- Proposed `SetCurrencyPanelShown(enabled)` in
  [Tracking/CurrencyPanel.lua](../../../../Tracking/CurrencyPanel.lua) writes only
  the active profile's master boolean and refreshes panel/layout/event demand.
  Add its LAM checkbox in `GetCurrencyPanelSettingsControls`.
- Modify `RefreshCurrencyPanel`, `PanelLayout.NormalVisible` and the explicit
  settings-preview exception in `UpdateVisibility` to follow one agreed rule,
  so a later ticker cannot undo the master choice.
- Retain notification predicates and baselines independently. Check event demand
  in [Core/Events.lua](../../../../Core/Events.lua) rather than assuming that hidden
  visual resources should stop notifications.
- Wire the agreed quick restore control to the same setter; keybind/XML changes
  are PENDING Q3, not assumed requirements. Audit reset/copy/profile-switch behavior.
- Test hiding/restoring with empty and nonempty selections, scene/preview states,
  retained notifications, unchanged bars and profile isolation in existing
  currency and panel-layout tests.

### Task 5: Add named diagnostic shortcuts and document delivered behavior

- Depends on: agreed button list; no dependency on Tasks 1-4 for button wiring.
- Spec coverage: AC6.
- Extend `CreateSettingsPanel`'s Debugging submenu in
  [Core/Settings.lua](../../../../Core/Settings.lua); "Run Diagnostic Tests" calls
  [Core/Init.lua](../../../../Core/Init.lua) `Debug` directly.
  Additional approved buttons invoke their named existing endpoints, not parsed
  arbitrary script text.
- Keep group-creation actions separate and their existing dialogs/readiness checks
  intact. Explain printed/persisted output and safe conditions for running tests.
  Add only meaningful callback-routing and mutation-confirmation regressions.
- After implementation, update the authoritative
  [UserManual.bbcode](<../../../Publishing/Source Documents/UserManual.bbcode>)
  and [Changelog.bbcode](<../../../Publishing/Source Documents/Changelog.bbcode>)
  from actual delivered behavior. Preserve the unrelated optional-integrations
  header addition. Do not change frozen 1.9.0 files.

### Task 6: Add tracker toolbar shortcuts (provisional C1)

- Depends on: approved Q6 behavior and completed location/action trace. Depends on
  Task 1 only if the agreed all-bank behavior introduces saved data.
- Spec coverage: AC8.
- Extend tracker controls in
  [Tracking/ItemTrackerPanel.xml](../../../../Tracking/ItemTrackerPanel.xml) and
  [Tracking/ItemTrackerPanel.lua](../../../../Tracking/ItemTrackerPanel.lua).
  Inspect existing title/row sizing before choosing button anchors.
- Proposed shared `SetTrackerShowEmpty(enabled)` updates the existing profile
  setting and calls `RefreshItemTrackerPanel`; wire both `OnTrackerMouseUp`'s
  menu callback and the new toolbar action to it. Do not duplicate preferences.
- Define the all-bank handler and its data flow only after spec Q6 is resolved;
  retain existing rule flags unless the author explicitly selects a persisted
  mode that changes them.
- Refresh toolbar state during tracker initialization/render and
  `RefreshProfileSettings`. Verify no overlap with title, rows or drag controls,
  and correct selected states after settings/menu/profile changes.
- Add focused tracker callback/state tests and approved in-game toolbar checks.

### Task 7: Add shared HUD show/hide and independent restoration (provisional D5)

- Depends on: approved Q7 behavior and completed visibility-writer trace.
  Depends on Task 4's currency predicate for consistent combined visibility.
- Spec coverage: AC9.
- Proposed `PanelLayout.SetPanelsSuppressed(suppressed)` in
  [Tracking/PanelLayout.lua](../../../../Tracking/PanelLayout.lua) owns the
  agreed session override and refreshes central visibility without changing
  individual settings, coordinates or notification demand.
- Compose the override with individual eligibility in `UpdateVisibility`.
  Trace direct hidden-state writes in currency, tracker and resource-bar refreshes
  so later renders cannot bypass it. Preview, reload and profile-switch behavior
  follow the agreed Q7 policy, not an assumed reset rule.
- Wire a shared action into panel context menus and the independently reachable
  restore endpoint. Exact bindings/settings/XML additions are PENDING Q7;
  menus on hidden panels alone are not a restore solution.
- Verify hide/restore with mixed enabled/disabled panels, currency master off,
  scene changes and active notifications. Reuse existing panel-layout tests;
  add in-game checks of the restore route with every panel hidden.

## Verification and acceptance mapping

| Spec criterion | Task | Test / command | Required evidence | Actual result |
|---|---|---|---|---|
| AC1, AC3, AC7 | 1 | `python Project\Tests\Run-RuleTests.py --test-filter "<agreed migration/default regex>"` | New defaults exact; all old effective values/positions retained; previous-reader rejection unchanged. | PENDING |
| AC2, AC3 | 2 | Existing panel-layout tests plus approved in-game fresh-profile/late-enable cases | Measured non-overlap/gap/viewport assertions, no saved-panel movement. | PENDING |
| AC4 | 3 | Tracker regressions; in-game startup/manual/profile/reload checks | Once-only collapse and preserved saved preferences. | PENDING |
| AC5 | 4 | Currency/layout regressions and in-game restore/scene/notification checks | Master respected without losing resources or alerts. | PENDING |
| AC6 | 5 | Stubbed settings callbacks; approved Debugging button execution | Correct routine/output; no unconfirmed mutation. | PENDING |
| AC8 | 6 | Tracker callback/state tests and in-game toolbar checks | Shared empty-item state, agreed all-bank semantics and unclipped controls. | PENDING |
| AC9 | 7 | Combined visibility tests and in-game independent restoration | Exact overlay coverage; individual choices/alerts preserved. | PENDING |
| AC1-AC9 | All | Offline Lua 5.1 runner, relevant full regression suite and approved UAT | Syntax/regression results and actual observed UX. | PENDING |

Use isolated test runtimes only; synthetic tests never write live SavedVariables
or move inventory. New fixtures must contain synthetic data. Before in-game schema
testing, label/verify DEV and RELEASE backups, select only one addon installation,
and follow the release process's logged-out restore/recovery safeguards.
UAT must use an actual older-schema backup; offline migration tests alone are not
sufficient. Rendering, UI scale, clipboard support and real event delivery require
in-game evidence, not claims from stubs.

## Independent plan review

Reviewer: PENDING
Reviewed plan/spec revision and source identity: PENDING
Review follows spec approval and resolution of blocking plan questions.

| Finding | Evidence | Tim's decision (if needed) | Resolution / re-review |
|---|---|---|---|
| Not yet reviewed | No review performed | PENDING | PENDING |

## Approvals

- Explicit spec approval and revision: PENDING
- Explicit plan approval and revision: PENDING
- Explicit GO to code: PENDING

## Implementation record and deviations

2026-11-28: Drafted specification and provisional plan for the approved four-item
discussion scope. No runtime changes, migration, implementation tests or review
performed for this feature.
2026-11-28: Added C1 and D5 provisionally at the author's request, with open
questions and conditional tasks. Neither addition authorizes coding.

## Independent code review and verification

- Reviewer and reviewed diff/source identity: PENDING
- Findings, corrections, decisions where needed, and re-review: PENDING
- Actual test results and retained evidence: PENDING
- Unavailable checks and remaining limitations: PENDING

## Acceptance and handoff

- Approved in-game test scope: PENDING
- Actual Tim-reported results: PENDING
- Explicit feature acceptance: PENDING
- Current spec, user docs, TODO, completed-work index, and archive links updated: PENDING
- Commit/merge authorization and outcome: PENDING
- Release: separate process; not authorized by feature acceptance.
