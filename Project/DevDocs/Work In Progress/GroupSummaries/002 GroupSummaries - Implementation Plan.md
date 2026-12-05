# Group Summaries: implementation plan

Status: PROVISIONAL - discussion draft; not approved; coding not authorized
TODO item: [D11, Group Summaries](../../../Tasks/TODO.md)
Spec: [Approved specification](<001 GroupSummaries - Specification.md>)
Approved spec SHA-256 at planning start: `525F82E1674CCA0413B23E3E93232746DF346B170DD8B8A8A8F28CA07B2ABA71`
Current spec SHA-256 after status/wording-only edits: `4895A13FF6221814FFE3AD38700B3AC5AB0D19359B785CA03005D97AB0E3F235`
Owner: @Tim-P
Updated: 2026-12-05

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).
The spec defines behavior; names, representations, and wiring below are
proposals until this plan is discussed and approved. Plan approval and a
separate GO are required before coding.

## Open questions

| ID | Question | What is needed to resolve it |
|---|---|---|
| Q1 | How should the new saved fields be represented and protected from older readers? | **Investigation / logic-data decision:** test the published schema-16 reader and current schema-16 DEV reader against synthetic new data without mutation, then agree the minimum safe schema and representation. |
| Q2 | How should a move preserve hidden currency positions and a temporarily removed group's order? | **Logic-data decision:** assess the temporary combined sequence proposed below against current editor behavior, profile switching and Undo; decide what happens if a group is restored before the editor closes. |
| Q3 | How should a missing icon or color be interpreted in automatic and manual modes? | **Logic-data decision:** reconcile the current automatic icon and tint behavior with a saved manual icon, optional color, and the picker's retained selection without inventing a user-visible default. |
| Q4 | What exact scope and ownership should the shared scan/update path use? | **Investigation:** verify that the proposed reuse of the tracker index and sliced jobs preserves its diagnostic, polling and performance guarantees with either panel independently enabled. |
| Q5 | What should happen to dormant preferences after a group is deleted or becomes unavailable? | **Investigation:** map the approved same-as-currency lifecycle to stable group keys and profile/reset behavior; bring a product decision back to Tim if existing behavior does not determine it. |

## Current implementation and prior art

- [Core/Init.lua](../../../../Core/Init.lua) initializes the current DEV
  1.10.1 with `SettingsVersion = 16`, calls `PrepareSavedVariables` before
  ZOS constructors, and initializes tracker before currency panel. DEV and
  release globals are different. The current published tag `v1.10.0` also
  has schema 16; the older `v1.9.0` baseline was schema 15. The older plan's
  statement that 15 was the published baseline is historical, not current.
- [Tracking/ItemDatabase.lua](../../../../Tracking/ItemDatabase.lua) owns the
  profile selector, rule resolution, all-profile preparation and validation,
  profile copy, editor snapshots, group mutation and shared item matching.
  `GetTrackerBagIdList` enumerates backpack, both bank bags and the virtual
  craft bag when ESO+ is active. `group.bagCount` is backpack; `group.bankCount`
  is the combined total, so bank-only is `bankCount - bagCount`.
- [Tracking/PreparedScanning.lua](../../../../Tracking/PreparedScanning.lua)
  scans matching groups and builds a slot index in one prepared pass.
  [Tracking/ItemTrackerPanel.lua](../../../../Tracking/ItemTrackerPanel.lua)
  owns the current sliced scan, incremental index, marker polling and tracker
  rendering. Both its job and inventory event handling currently stop when the
  tracker is disabled, so the existing index is not yet a shared service.
- `BuildDisplayList` returns a flat list below the tracker grouping threshold;
  heading-only groups need a separate first section even on that path.
  `ProcessGroupsAndMembers` selects the current automatic group icon from
  relevant matching items, with special handling for Miscellaneous and an
  empty-slot fallback.
- [Tracking/CurrencyPanel.lua](../../../../Tracking/CurrencyPanel.lua) has
  per-entry numeric order, resource collection, grid rendering and show-empty
  handling. Existing split currencies display separate location values. The
  approved group summary instead shows one combined value for Both.
  [Tracking/EditPanelCurrenciesTab.lua](../../../../Tracking/EditPanelCurrenciesTab.lua)
  maintains shown/hidden row lists per visit; current movement saves only
  shown rows. [Tracking/EditPanelTabManager.lua](../../../../Tracking/EditPanelTabManager.lua)
  owns visit-scoped Undo.
- [Core/Events.lua](../../../../Core/Events.lua) debounces updates and
  registers slot/full-inventory listeners based on consumers. FCO marker
  polling currently depends on tracker visibility; it must also work for
  displayed summaries without changing tracker behavior.

## Technical options and decisions

| ID | Alternatives and trade-offs | Recommendation | Agreed choice and evidence |
|---|---|---|---|
| D1 | Existing order indices versus a second persisted combined list. | Keep one numeric order per currency, capacity or group; use a temporary combined sequence for moves and deterministic name ties. | Tim preferred no separate maintained list; hidden-row details remain Q2. |
| D2 | Extend `display.group` with `headingOnly` versus replace it with a mode. | Add an optional flag, preserve existing `group` semantics and reject contradictory combinations; verify older-reader safety. | PENDING plan discussion. |
| D3 | Scan independently for each panel versus share the existing prepared scan and index. | Share one index/job, with consumers independent of either panel's visibility; keep scan diagnostics and incremental behavior. | PENDING feasibility investigation and plan discussion. |
| D4 | Retain hidden/unavailable preferences versus remove them as soon as the group disappears. | Follow currency discovery's existing dormant-preference model where applicable; distinguish an explicit None from unavailable. Confirm deletion/recreation behavior before implementation. | PENDING Q5. |

## SavedVariables changes and migration

The feature adds persisted group presentation, grouping mode and Summary
membership/order. The current released reader is schema 16, not schema 15.
Whether schema 17 is required is **PENDING actual older-reader tests**: a bump
is appropriate if schema 16 can mishandle the new data. Use no more than one
schema bump in this release. If a bump is required, migrate all supported
profiles before constructors and verify the released v1.10.0 reader rejects
new data without mutation; perform the corresponding safety test for older
DEV readers and restore a verified compatible backup before using an unsafe
older DEV build. If no bump is needed, document evidence that older readers
safely preserve or reject every new field and combination.

### Proposed file shape - synthetic, not an approved design

`<account>`, `<character>`, `<group-key>` and `<currency-id>` are placeholders.
Example values are not defaults. Release uses
`InventoryCompanion_SavedVariables` rather than the DEV global shown.

```lua
InventoryCompanion_SavedVariables_dev = {
    Default = {
        ["<account>"] = {
            ["$AccountWide"] = {
                version = 16,                         -- existing; schema decision pending
                trackedRules = {                      -- existing profile-owned rules
                    ["<group-key>"] = {
                        display = {
                            group = true,              -- existing grouping flag
                            headingOnly = true,        -- NEW optional flag, proposal
                        },
                        icon = "<texture-path>",       -- NEW optional manual icon, proposal
                        iconColor = { 1, 0.3, 0.3, 1 }, -- NEW optional RGBA, proposal
                    },
                },
                PanelSettings = {                     -- existing profile settings
                    Currency = {                      -- retained internal key
                        currencyPreferences = {
                            [<currency-id>] = { order = 1 }, -- existing
                        },
                        capacityPreferences = {
                            bag = { order = 2 },       -- existing
                        },
                        groupPreferences = {            -- NEW, proposal
                            ["<group-key>"] = {
                                show = "bag",           -- bag, bank or both
                                order = 3,              -- optional positive integer
                            },
                        },
                    },
                },
            },
            ["<character>"] = {
                useCharacterItemList = true,           -- existing selector
                -- Own trackedRules and PanelSettings when character-specific.
            },
        },
    },
}
```

In this proposal, omitted `headingOnly` retains the existing Grouped/Not
grouped behavior, omitted group membership means not added, and keys use the
stable rule key rather than the editable displayed name. `None`, the picker
preview, editor selection and the temporary combined ordering are visit state,
not separate permanent lists. A group set to None is immediately absent from
the panel, stays available during the visit and is forgotten when it closes.
Icon and color are group data and survive removal from the Summary Panel.
Nil icon/color semantics and the exact moment membership is removed remain
Q2/Q3; do not make unsupported nil combinations silently default.

## Data, compatibility and failure contracts

- Extend `ValidateSavedRules`, `CheckDisplay`, `ValidatePanelSettings` and
  `PrepareSavedVariables` to validate new fields in every account and
  character profile before any ZOS constructor. Check boolean flags, legal
  mode combinations, group key/value types, valid `show` enum, finite positive
  integer order, valid icon path and four finite RGBA components in range.
  Missing optional legacy fields inherit existing behavior. Report malformed
  external saved data with its profile/field context; preserve unrelated
  fields, and do not silently repair contradictory maintained state.
- Build and validate migration candidates for all profiles before committing
  any; preserve unrelated rules, currency notification preferences, panel
  positions and account/character selection. Test older-reader rejection or
  preservation against both global names, without touching live data.
- Extend `CopyItemListProfile`, `CopyProfile`, `CaptureEditorState` and
  `RestoreEditorState` for the relevant new group and panel fields. Keep
  editor Undo scoped to its own visit; switching profile/tab closes the old
  visit and invalidates temporary rows. Retain the current reset semantics
  unless the approved spec explicitly changes them.
- Rule/display name changes retain the stable group identity. For hidden or
  inactive groups, keep saved preferences while excluding the group from the
  panel as specified; on return, rediscover it without duplicating a row.
  Resolve deleted-key retention and recreation under Q5. Existing currencies
  keep their own independently saved notifications.
- Internal calls and required state fail at their source. Guard external ESO,
  FCO, texture availability and saved-data boundaries as appropriate; report
  invalid data or external failure rather than substituting a success-shaped
  count or icon. A canceled or stale scan never publishes partial results.

## Implementation tasks

### Task 1: Group and panel data contracts

- **Depends on:** Q1-Q3 and Q5 decisions; no other task.
- **Spec coverage:** grouping/defaults, per-group icon and color, persistence,
  membership, profile and lifecycle preservation.
- **Files and methods:** modify `Tracking\ItemDatabase.lua`
  (`CheckDisplay`, `ValidateSavedRules`, `ValidatePanelSettings`,
  `PrepareSavedVariables`, `GetRuntimeRules`, `GetActiveTrackedRules`,
  `CopyItemListProfile`, `CopyProfile`, `DeleteCustomRule`, `ResetRule`,
  `CaptureEditorState`, `RestoreEditorState`); defaults as required in
  `Core\Constants.lua`; `Core\Init.lua` only if a schema bump is justified.
- **Contracts:** extend the rule resolver and validators with the agreed three
  modes and icon/color fields. Add group preference accessors in
  `Tracking\CurrencyPanel.lua` analogous to `GetCurrencyPreference`, with
  stable group keys and the agreed enum/order validation. Mutators invalidate
  the rule/cache revision only when the corresponding rule changes; panel
  preference writes do not alter currency notifications.
- **Caller order and state:** `Initialize` calls `PrepareSavedVariables`
  before constructors, then `ValidateSavedRuleProfiles`. Resolve fields into
  the currently selected profile; existing group editor and Summary editor
  mutators call the relevant setters, then refresh both affected consumers
  and `UpdateEventRegistry`. Copy, reset, deletion, Undo and profile change
  use the same validated contracts, not parallel representations.
- **Verification:** synthetic schema-15/16 profiles and new profiles; all
  grouping modes, malformed nested values, unknown unrelated fields,
  multi-account atomicity, profile copy/selection, delete/reset/Undo, both
  older readers and both globals. Actual older-schema backup UAT is required
  if a schema bump occurs.

### Task 2: Shared matching snapshots and update delivery

- **Depends on:** Task 1's resolved rule/membership contracts.
- **Spec coverage:** counts, overlap, locations, independent panels, existing
  behavior and updates.
- **Files and methods:** modify `Tracking\ItemTrackerPanel.lua`
  (`GetTrackerDisplayList`, `StartSlicedTrackerRefresh`,
  `ApplyTrackerSlotUpdates`, `QueueTrackerSlotUpdate`,
  `NoteTrackerFullInventoryUpdate`, `PollTrackerMarkers`,
  `StartTrackerMarkerPolling`, `RefreshItemTrackerPanel`);
  `Tracking\ItemDatabase.lua` (`GetTrackerBagIdList`,
  `BuildTrackerSnapshotFromSlotIndex`, `GetTrackerContext`);
  `Core\Events.lua` (`ShouldListenSlotUpdate`,
  `ShouldListenFullInventoryUpdate`, `OnInventorySlotUpdate`,
  `OnFullInventoryUpdate`); and `Tracking\CurrencyPanel.lua`
  (`RefreshCurrencyPanel`).
- **Contracts:** introduce a small shared-consumer predicate and snapshot
  publication interface in `ItemTrackerPanel.lua`, or extract the existing
  index/job to a dedicated module only if Q4 demonstrates that this is safer.
  One current index/snapshot is owned independently of either visible panel;
  consumers receive only a complete snapshot for the current profile, rule
  revision, bank/subscriber state and generation. `snapshot.groups[key]`
  supplies backpack and combined counts; derive bank-only by subtraction and
  Both as one total. Count matching quantities once per group, allowing
  overlaps. Preserve existing scan/marker APIs and diagnostics.
- **Caller order:** `Initialize` starts the existing panels, then the current
  consumer predicate enables snapshot work. Relevant rule/profile/show
  changes invalidate and request a scan; slot events queue the existing
  incremental index update; full updates trigger rescan. Job completion
  publishes to enabled consumers, with tracker rendering separately gated by
  its own visibility and Summary rendering gated by its own visibility.
  Reconcile dirty slots and rerun full updates as the existing sliced job
  does. Extend FCO availability and marker polling to work when only Summary
  needs it, without enabling tracker rendering. Recompute event registry
  when the last consumer is enabled or disabled.
- **State and failures:** discard stale generations on profile/rule/bank or
  subscription changes; stop pending work only when no consumer needs it.
  Keep the existing mismatch/resync diagnostics and do not silently swallow
  coroutine failures. Do not save scan snapshots or mutate inventory.
- **Verification:** synthetic multiple stacks, overlapping groups and all
  four supported bag IDs; Bag 5 plus Bank 7 produces Both 12. Test tracker
  off/Summary on and the reverse, rapid slot bursts, full updates during a
  sliced scan, profile changes, FCO availability and marker changes, and
  no consumers. Assert one shared initial scan rather than one per panel,
  no full scan per slot event, coalescing of a burst, and no refresh after
  last consumer disables. Compare scan timing/slice diagnostics to the
  existing safe synthetic performance baseline; report actual results.

### Task 3: Tracker heading-only section

- **Depends on:** Tasks 1 and 2.
- **Spec coverage:** heading-only mode, first alphabetical section, divider,
  independent regular ordering and existing defaults.
- **Files and methods:** modify `Tracking\EditPanelItemsTab.lua` and
  `Tracking\EditPanelItemsTab.xml` for the existing grouping control;
  `Tracking\ItemTrackerPanel.lua` (`BuildDisplayList`,
  `CollectSortedGroupNames`, `ProcessGroupsAndMembers`, `BuildLayoutModel`,
  `SelectRows`, `PopulateBaseRow`, `RenderPopulatedRows`) and
  `Tracking\ItemTrackerPanel.xml` for the divider if needed.
- **Contracts:** the grouping control reads/writes Grouped, Not grouped or
  Heading only through the validated mode contract. Build heading-only rows
  from group header data before applying the existing threshold/regular-list
  logic, sort that section by displayed name, omit child rows, and keep the
  existing regular ordering and row behavior. Render a subtle divider only
  between nonempty sections with the same background. Heading-only rows must
  not acquire expansion controls or be expanded by row-budget layout.
- **Caller order:** mode selection updates the rule, invalidates the snapshot
  if needed, refreshes the editor and tracker; shared snapshot publication
  triggers the tracker list build only when tracker is enabled. Existing
  collapse/expand, row budget, scrolling, wrapping and per-item options
  continue to apply to regular entries.
- **Verification:** groups with displayed names different from rule keys,
  above and below threshold, overlapping matches and an empty section;
  assert row sequence, no children or expand controls, divider placement,
  and unchanged regular row ordering/layout. Verify divider visually in game.

### Task 4: Summary editor, ordering and visit lifecycle

- **Depends on:** Tasks 1 and 2; Q2 and Q5 resolved.
- **Spec coverage:** add/select Show, ordering with resources, None/restore,
  preserved notifications, group availability and reload behavior.
- **Files and methods:** modify `Tracking\EditPanelCurrenciesTab.xml` and
  `Tracking\EditPanelCurrenciesTab.lua` (`StartVisit`, `CurrentRows`,
  `Orderable`, `MoveSelection`, `OpenOptions`, `PopulateRow`,
  `RefreshCurrenciesEditor`, scene show/hide callbacks);
  `Tracking\CurrencyPanel.lua` (`GetResourceEntries`,
  `GetResourceSettingsRows`, `GetCurrencyEditorRows`,
  `SetCurrencyEditorShow`, `SaveSettingsRowOrder`,
  `SaveCurrencyEditorOrder`); `Tracking\EditPanelTabManager.lua`
  (`RefreshEditorChrome`, `OpenEditorTab`); editor snapshot methods from
  Task 1.
- **Contracts:** add a distinct group row kind keyed by stable rule key.
  The dropdown lists eligible not-shown groups; Show adds with Bag/Bank/Both
  and appends. Group Show has those choices plus None, no Notify. Setting None
  removes the panel entry immediately and keeps one temporary editor row;
  closing/switching profile or tab clears it, without affecting group icon
  data. Restoring it cannot create a duplicate. Preserve currency/capacity
  row behavior and notification settings.
- **Ordering:** merge group/currency/capacity order values without a second
  saved sequence. Proposed move calculation uses a temporary full sequence
  containing ordered hidden currencies; reorder only visible slots, then
  save unique indices for that sequence. For example, A, hidden currency, B
  becomes B, hidden currency, A on moving B up. Investigate legacy ties and
  unordered currencies before normalizing; alphabetic tie-breaking and a
  stable final key make sorting deterministic. Decide restore-in-visit
  position under Q2, not by an implicit fallback.
- **Caller order:** scene show starts a visit and captures Undo; selector and
  Show callbacks update profile data, then editor, shared snapshot consumers,
  panel and event registration. Scene hide/profile switch finalizes temporary
  removal and discards visit state. Undo validates/restores the snapshot and
  refreshes all affected consumers, not unrelated settings.
- **Verification:** add three groups with each location, move mixed
  multi-selection past hidden currencies, equal orders, remove/restore/close,
  dropdown duplicates, profile changes and visit Undo. Confirm currencies'
  hidden and notification preferences remain unchanged; reload preserves the
  resulting visible order.

### Task 5: Summary rendering and group icon picker

- **Depends on:** Tasks 1, 2 and 4; Q3 resolved.
- **Spec coverage:** single summary cell/value, automatic/manual icon and color,
  picker, tint, name on hover, empty and unavailable groups.
- **Files and methods:** modify `Tracking\CurrencyPanel.lua`
  (`GetResourceEntries`, `GetVisibleGridEntries`, `GetEntryText`,
  `ShowCellTooltip`, `RefreshCurrencyPanel`,
  `InitializeCurrencyGridColumns`, `GetCurrencyPanelSettingsControls`);
  `Tracking\EditPanelGroupsTab.xml` and
  `Tracking\EditPanelGroupsTab.lua` (`PopulateSingleGroupPane`,
  `RefreshGroupsEditor`, group edit callbacks).
- **Contracts:** create a group grid entry with stable key, current displayed
  name, selected-location count from the shared snapshot, and automatic or
  manual texture/color. Render one numeric value for Both, preserve existing
  currency/capacity formatting and show-zero policy, and supply full group
  name on hover using existing tooltip conventions. Count group cells in
  grid-column discovery and in panel visibility independently of currency
  and capacity listeners. Hidden/inactive and deleted cases use the approved
  existing-behavior mapping; do not confuse no matching items with an
  unavailable group.
- **Picker:** add one scrollable selector with the 90 approved ESO textures,
  color control, live recolored grid and panel-size preview. Retain selection
  on reopen and allow changing only color. Use existing ESO color-picker
  patterns and track temporary picker state separately until accepted; honor
  normal cancel behavior. Keep the existing automatic icon algorithm,
  including Miscellaneous and empty fallback, and other-panel icon behavior.
  Do not assume offline tint simulations prove in-game rendering.
- **Caller order:** group pane opens the picker for the selected stable key;
  changes/confirmation write the agreed group fields, update the editor and
  Summary Panel, and participate in group-editor Undo. Inventory/rule changes
  recompute automatic icons via the shared snapshot rather than depending on
  tracker being enabled. Update grid limit on membership changes without
  losing the saved column preference.
- **Verification:** each mode, color-only edit and cancel/Undo, icon settings
  surviving None, automatic icon change and empty fallback, hover identity,
  zero visibility, dynamically added cells and independent tracker state.
  In ESO test the full icon grid and stolen marker for tint and readability.

### Task 6: User-facing names and documentation

- **Depends on:** Tasks 3-5 for final UI behavior; text inventory may be
  prepared independently.
- **Spec coverage:** Summary Panel, Summary and Manage Summary naming, user
  navigation and preserved saved preferences/positions.
- **Files and methods:** visible labels in
  `Tracking\EditPanelItemsTab.xml`, `Tracking\EditPanelCurrenciesTab.xml`,
  `Tracking\EditPanelGroupsTab.xml`, `Tracking\EditPanelAutoCategoryTab.xml`,
  `Tracking\CurrencyPanel.lua` and `Core\Settings.lua`; update
  `Project\Publishing\Source Documents\ReadMe-Body.bbcode`,
  `UserManual.bbcode` and the current unreleased `Changelog.bbcode` entry.
- **Contracts and wiring:** rename visible navigation, window title, settings
  and help text coherently; retain internal Currency scene/control names,
  SavedVariables keys and positions unless necessary for a documented
  compatibility reason. Explain new group controls, combined count and picker
  without claiming untested functionality. Preserve prior released changelog
  history.
- **Verification:** inspect each tab, settings navigation and docs; verify
  profile/panel position unchanged after reload and package conversion.

## Verification and acceptance mapping

Test names below are proposed additions to existing harnesses, not results.
Run focused cases first using
`python Project\Tests\Run-RuleTests.py --test-filter "<regex>"`; use the
normal complete runner when integration or baseline comparison requires it.
Use Lua 5.1 via `lupa.lua51`, not the default runtime. XML structure checks
and compilation are part of the runner. Do not mutate live inventory or live
SavedVariables in synthetic tests.

| Spec criterion | Task | Proposed verification and required evidence | Result |
|---|---|---|---|
| Heading only, no child rows | 1, 3 | `TrackerPanelTests.lua`: selected mode produces one header and no children/expand action. | PENDING |
| New group defaults | 1, 3, 4 | `RulePersistenceTests.lua`, `ItemEditorTests.lua`: existing defaults, Grouped, no Summary membership. | PENDING |
| First, alphabetical, separated tracker section | 3 | `TrackerPanelTests.lua` plus in-game visual check: displayed-name ordering, threshold cases, divider/background and unchanged regular order. | PENDING |
| Both summary options usable together | 2-5 | `FeatureAcceptanceTests.lua` plus in-game: same group in tracker and Summary simultaneously and independently. | PENDING |
| Individual quantities and overlapping groups | 2 | `PreparedScanningTests.lua` / `TrackerPanelTests.lua`: stacks 2+3 and overlapping groups independently total 5. | PENDING |
| Bag, bank, craft bag, subscriber bank and Both | 2, 5 | Synthetic bag-ID matrix, including Bag 5/Bank 7/Both 12; in-game ESO+ observation. | PENDING |
| Add and order, Show choices, no Notify | 4 | `CurrencyGridColumnsTests.lua`: new rows, three location selections, None and no group Notify. | PENDING |
| New entry at bottom and movable | 4 | Mixed resources and group movement, including hidden ordered currency and tie handling. | PENDING |
| None temporarily available; close forgets; currency notifications retained | 1, 4 | Visit, restore, close/reopen, Undo and profile-switch tests; existing currency notifications survive. | PENDING |
| One cell, icon/value, group settings survive removal | 1, 4, 5 | `CurrencyGridColumnsTests.lua`, `GroupEditorTests.lua`: one combined value, one cell, manual/automatic choices and retention. | PENDING |
| Existing automatic and other-panel icon behavior | 2, 5 | Automatic icon quality/tie/fallback and Miscellaneous regression; unchanged tracker/transfer icons. | PENDING |
| In-game tint and legibility including stolen marker | 5 | Tim's actual in-game observations of all 90 textures, panel-size result and stolen marker. | PENDING |
| Recolored picker grid, result preview, color-only edit | 5 | UI callbacks/Undo tests and in-game visual inspection, including cancel. | PENDING |
| Mixed order persists across reload | 1, 4 | SavedVariables round-trip and in-game reload, with profile isolation. | PENDING |
| Existing count display and panel interactions | 2, 3, 5 | Existing tracker tests and currency tests, with approved Both-as-one-total exception; visibility, thresholds and reload. | PENDING |
| Inactive groups behave like hidden in Summary | 2, 4, 5 | FCO disabled/unavailable/re-enabled and hidden/unhidden: same Summary treatment, no unexpected tracker change. | PENDING |
| Empty/hidden/deleted/renamed group lifecycle | 1, 4, 5 | Discovery, zero setting, stable identity, dormant preference and Q5 regression cases; in-game check. | PENDING |
| Summary names, settings and positions | 6 | XML/settings tests and in-game navigation; existing saved values and panel positions survive. | PENDING |
| All-profile compatibility and downgrade protection | 1 | `SavedVariablesTests.lua`, actual published and older DEV reader against synthetic files, no mutation on rejection; actual older-schema backup UAT if bumped. | PENDING |
| Performance and event safety | 2 | Safe synthetic inventory burst and existing in-game diagnostics; report actual scans, timing, maximum slice and tracker-disabled path. | PENDING |

Offline UI stubs cannot prove ESO rendering, real event delivery, icon tint or
actual older-schema migration. Record the approved in-game scope, real results
and runtime identity separately; back up and restore SavedVariables following
release safeguards where migration UAT is required.

## Independent plan review

Reviewer: PENDING, after discussion resolves the plan's open questions.
Reviewed plan/spec revision and source identity: PENDING.
Findings, decisions and focused re-review: PENDING.

## Approvals

- Explicit spec approval: Tim, 2026-12-05; approved revision hash above.
- Explicit plan approval and revision: PENDING.
- Explicit GO to code: PENDING.

## Implementation record and deviations

PENDING - no implementation authorized or performed.

## Independent code review and verification

Reviewer, reviewed source identity, findings and actual test results: PENDING.

## Acceptance and handoff

Approved in-game scope, actual results, feature acceptance and closeout:
PENDING. Release follows a separate process and is not authorized by feature
acceptance.
