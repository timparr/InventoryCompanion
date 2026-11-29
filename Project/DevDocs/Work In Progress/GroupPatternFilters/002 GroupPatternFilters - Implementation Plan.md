# Additional Group Filters: implementation plan

Status: PROVISIONAL - awaiting feasibility spike; not approved; coding not authorized
TODO item: [D9](../../../Tasks/TODO.md)
Spec: [001 GroupPatternFilters - Specification.md](<001 GroupPatternFilters - Specification.md>) (draft)
Owner: @Tim-P
Updated: 2026-11-29

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).
This is a source-grounded starting plan, not a GO to implement unresolved choices.
The spec owns product behavior; technical names/shapes below are proposals.
See [local feasibility research](<003 GroupPatternFilters - Local Feasibility Research.md>)
for source-backed filter evidence and remaining live/context limitations.
The [feasibility spike and test plan](<004 GroupPatternFilters - Feasibility Spike.md>)
must establish the missing implementation facts before this plan can be finalized.

## Open questions

| ID | Question | What is needed to resolve it |
|---|---|---|
| P1 | Which facts/APIs support the selected checks, including Items: Treasures, in all consumers? | **Investigation:** current-character creator feasibility is established. Validate the agreed alliance ID list and current-alliance behavior; verify remaining checks and consumer context requirements. Record per-check/context truth tables and escalate unsupported checks rather than silently dropping them. |
| P2 | Can creator names be compared consistently with the current roster in every consumer? | **Investigation:** verify creator/roster formatting, account/server scope and selected-character availability. Tim accepted that old names and deleted characters no longer match; roster-name matching is not independent proof of account ownership. |
| P3 | What is the final persisted shape and unknown-fact behavior? | **Logic/data-design decision:** apply the agreed Include OR / Exclude veto rule, resolve remaining spec questions, then freeze one minimal representation and truth tables. |
| P4 | Which mutations refresh filter facts and matching caches? | **Investigation:** trace junk/binding and relevant context events through scanning/tracker/AutoCategory paths; prove refresh without quantity changes. |
| P5 | Which schema-15 reader baselines must be tested, and what is the next schema at coding time? | **Investigation:** include published v1.9.0 and the completed transfer build; verify refusal before mutation using existing isolated reader fixtures. |
| P6 | How are actual BoE trade restrictions determined? | **Investigation:** validate unbound status and any other restrictions; do not assume binding status alone proves tradeability. |

## Current implementation and prior art

Inspected source baseline: `e6d71f68` on main, plus the separate uncommitted
changelog editorial revision. No runtime changes for D9 have been made.

- [ItemDatabase.lua](../../../../Tracking/ItemDatabase.lua):
  `ValidateSavedRules` (line 346), `ValidateSavedRuleProfiles` (441),
  `NormalizeRule` (577), `PrepareSavedVariables` (1409),
  `GetRuntimeRules` (1708), `GetActiveTrackedRules` (1849),
  `UpdateRuleMarkerConditions` (2140), `HasResettableRuleOverrides` (2154),
  `ResetRule` (2180), `ItemMatchesCompiledRule` (2349),
  `ItemMatchesRuntimeRule` (2405) and `findMatchingRulesCompiled` (2541)
  provide validation, lifecycle, shared matching and reusable marker-answer reads.
- `GetActiveTrackedRules` explicitly projects fields; adding a field only to
  `GetRuntimeRules` would lose it on editor/tracker views.
- `BuildMasterItemList` also explicitly projects compiled rule fields and groups
  master records by item ID while matching individual slots. Carry filters through
  both projections and test same-ID items with different slot metadata and
  incremental cache updates.
- [EditPanelGroupsTab.lua](../../../../Tracking/EditPanelGroupsTab.lua):
  `SaveMarkerChange` (484) demonstrates draft-safe row mutation, saved-rule updates,
  editor/tracker refresh and marker-poll lifecycle. Reuse the pattern, not its
  FCO-specific payload.
- [BankTransfers.lua](../../../../Banking/BankTransfers.lua):
  `TransferRuleMembership` (900) snapshots matching fields;
  `GroupTransferStillValid` (912) compares them. New conditions must participate
  or an edit could leave a running queue using stale membership.
  Crafted collection around 1127 establishes current-character creator feasibility.
  Tim explicitly included Crafting: Created by me on 2026-11-29. Integration and regression
  tests remain required; basic feasibility is no longer an open investigation.
- [AutoCategoryIntegration.lua](../../../../Tracking/AutoCategoryIntegration.lua):
  registered `MatchesRule` around 1107 calls `ItemMatchesRuntimeRule` with the
  checking item link, bag and slot. Extend the shared matcher, not AC expressions
  with a second filter implementation.
- [Constants.lua](../../../../Core/Constants.lua): Miscellaneous is virtual with
  empty patterns. Preserve this presentation helper rather than repurposing it.
- [Init.lua](../../../../Core/Init.lua): `SettingsVersion = 15`.
  The [AutoCategory master spec](../../Archive/FeatureSpecs/AutoCategoryIntegration.md)
  defines integration invariants; its schema-10/dependency notes are dated history.

## Technical options and decisions

| ID | Alternatives and trade-offs | Recommendation | Agreed choice |
|---|---|---|---|
| T1 | Local filter definitions in ItemDatabase versus a new generic engine/module. | A small local definition table and helpers in the existing module; no new production file unless size/cohesion justifies it. | PENDING |
| T2 | Persist display text/creator names versus stable filter IDs and typed parameters. | Stable filter IDs; verified character identity for selected-alt parameters, with labels derived separately. | PENDING identity investigation |
| T3 | Duplicate API reads in every group versus a per-item matching-pass fact cache. | Read-through facts scoped to one item/pass; no long-lived cache without mutation invalidation. | PENDING event/API assessment |
| T4 | New predicates embedded in consumers versus compiled shared conditions. | Compile via GetRuntimeRules and evaluate through existing matching entry points. | PENDING plan approval |

## SavedVariables changes and migration

New include and exclude predicates change the meaning of saved groups. The inspected
schema-15 matcher does not evaluate them; an older build could consequently miss
items or match and transfer more items. Plan a schema increment before writing any new condition.
With the present baseline the next schema would be 16; recheck before coding if
another approved feature advances it. Do not change runtime/schema versions now.

Provisional example only; representation still requires review:

```lua
trackedRules = {
    example_group = {
        -- Existing patterns, markers, display and transferEnabled are retained.
        itemFilters = {
            include = {
                { id = "craftedByCharacter", characterId = "synthetic-character-id" },
            },
            exclude = {
                { id = "bindOnEquip" },
            },
        },
    },
}
```

- Before: no `itemFilters` field. After migration: absent means unchanged matching;
  do not create filters on old groups or infer them from the legacy crafted list.
- Exact fields/operators depend on P3 and must be reviewed before implementation.
- Validate all active/inactive account/character profiles and retained backups
  before ZOS constructors or data mutation, using the existing preparation path.
- Preserve unrelated fields, deleted-built-in tombstones, transfer participation,
  AutoCategory positions and editor/profile backups.
- Validate known IDs, dense entries, allowed parameters and ownership. Reject
  malformed data explicitly; a valid saved selection whose character is unavailable
  is a separate external availability case, not permission to retarget it.
- Existing older-reader tests must prove refusal without mutation at the new
  schema, including the schema-15 transfer build. Use synthetic SavedVariables only.
- Actual older-schema backup migration UAT is required before normal game-data
  acceptance; follow the release checklist's backup/logout/restore safeguards.

## Data, compatibility, and failure contracts

- Keep maintained functions/state direct and fail near contract violations.
  Boundary checks cover saved/imported data, ESO facts and optional-addon context.
- Define **unknown/unavailable** separately from false. Do not negate an unknown
  answer into an eligible item or ignore an unavailable exclusion.
- No new filter means zero new metadata API reads and unchanged existing truth
  tables. Existing marker-availability behavior is not an unrelated redesign.
- The fact cache belongs to one item/matching pass, not the saved profile or the
  compiled rules. Do not reuse facts across replaced slots or metadata mutations.
- Current-character/alliance values are runtime context; selected-alt identity
  is persisted only after its identity contract is verified.
- For the two PVP filters, use a maintained Lua table of the 42 alliance-specific
  IDs recorded in the [research](<003 GroupPatternFilters - Local Feasibility Research.md>).
  Compare the listed alliance with `GetUnitAlliance("player")`, without a
  PersonalAssistant dependency or localized name matching. Shared and unlisted
  IDs match neither filter; an unavailable current alliance is an unknown fact,
  not a match for the opposite filter.
- Use repository notifications/inactivity reasons for external capability failures;
  do not add broad catches, silent fallback ownership or success-shaped results.

## Implementation tasks

### Task 1: Resolve API facts and product contracts

- Depends on: None; product approval gates remain prerequisites for coding.
- Spec coverage: AC1-AC4, AC8-AC9, AC11.
- Files/methods: inspect the current shared matcher, crafted collection and existing
  scanning/event paths; consult ESO API evidence without altering production.
- Changes: record exact true/false/unknown tables for each selected check, including
  Items: Treasures, required context and update events. Resolve spec choices and revise
  this plan accordingly; discuss any unsupported check with Tim rather than
  silently removing it.
- Master writ readiness sums matching quantities across the current character's
  inventory and currently accessible bank or storage. Evaluate each available
  sealed writ independently without allocating or reserving stock, including
  duplicate or overlapping writs; accepted writ quests are not writ items.
  Investigate matching every supported craft and detecting storage availability.
- Test split quantities, insufficient combined stock and duplicate/overlapping
  writs sharing stock; exclude inaccessible storage and refresh when storage
  opens or closes or relevant items move or change quantity.
- Validate the recorded alliance IDs and current-alliance behavior in relevant
  contexts; test all 42 IDs for each current alliance and shared/unlisted IDs.
  The source list is a maintained catalogue, not proof it includes every eligible
  item; do not infer an alliance from an unlisted ID or a failed quickslot check.
- Caller/data flow: map item link/bag/slot and current/selected character data from
  each consumer to the same fact definitions. Do not infer account ownership.
- Preservation/errors: unsupported facts remain explicitly unsupported; no surrogate
  name-pattern match or guessed API success.
- Verification: small read-only in-game/API investigations where needed; synthetic
  fixtures are not proof of actual ESO capabilities.

### Task 2: Add safe persistence and group lifecycle

- Depends on: Task 1, approved schema/representation and explicit GO to code.
- Spec coverage: AC5-AC7, AC10.
- Files/methods: modify `Core\Init.lua` SettingsVersion and
  `Tracking\ItemDatabase.lua` validation, normalization, profile preparation,
  copy/reset/backup/undo and rule projection paths.
- Proposed methods:
  - Local `CheckItemFilters(filters, context)`: validate the agreed saved shape,
    IDs and typed parameters without mutating unrelated values.
  - `UpdateRuleItemFilters(ruleName, filters)`: validate an editable existing group,
    copy the accepted payload into the active owning profile, prune optional empty
    data, invalidate rule caches and use the existing rule-mutation notification.
- Caller wiring: `PrepareSavedVariables` validates/migrates all profiles/backups
  before constructors; the editor calls the updater; `GetRuntimeRules` and
  `GetActiveTrackedRules` carry the new data to all consumers.
- State: saved configuration belongs to trackedRules; resolved predicates/facts
  must not be serialized or accidentally shared between profile copies.
- Preservation/errors: built-in reset removes filter overrides consistently;
  custom reset/delete/undo/copy retain their existing contracts. Virtual groups
  and deleted-built-in records cannot acquire unsupported condition payloads.
- Verification: extend `Project\Tests\SavedVariablesTests.lua` and
  `Project\Tests\GroupEditorTests.lua` for all-profile validation, preservation,
  lifecycle and actual older-reader refusal.

### Task 3: Compile and evaluate in the shared matcher

- Depends on: Tasks 1-2.
- Spec coverage: AC1-AC4, AC8-AC11.
- Files/methods: `Tracking\ItemDatabase.lua`; prefer local definitions/helpers.
- Proposed methods:
  - `GetItemFilterDefinitions()`: expose the approved UI catalogue/parameter
    descriptions without giving callers mutable predicate state.
  - Local `CompileItemFilters(filters)`: resolve validated stable IDs into the
    agreed predicate/combination description; unknown owned IDs are errors.
  - Local `EvaluateItemFilters(compiled, facts)`: apply approved boolean and
    availability tables; return only known eligible results.
- Caller wiring: `GetRuntimeRules` compiles conditions; `ItemMatchesRuntimeRule`
  and `ItemMatchesCompiledRule` evaluate them without bypassing existing exclusion
  vetoes. `findMatchingRulesCompiled` shares needed facts across groups for the
  same item, as it already shares marker answers. Preserve the existing fifth
  marker-answer argument if adding an optional fact-context argument.
- State: current identity/availability comes from the verified runtime context;
  facts are per pass and have explicit known/value status. No filters takes the
  existing matching path without new reads.
- Verification: extend `Core\RuleTests.lua` with focused matching/unknown/exclusion
  cases and instrumented zero/one-read assertions; add runner stubs only where
  new behavior actually requires them.

### Task 4: Add editor rows and safe parameter selection

- Depends on: Tasks 2-3 and approved UI/combination choices.
- Spec coverage: AC3, AC5-AC6, AC10.
- Files/methods: `Tracking\EditPanelGroupsTab.lua` and
  `Tracking\EditPanelGroupsTab.xml`, with existing `RefreshGroupsEditor`,
  draft-selection and visit-scoped undo patterns.
- Proposed local `SaveItemFilterChange`: assemble a validated replacement payload
  from the selected group and draft row, call `UpdateRuleItemFilters`, then refresh
  the editor/tracker through existing hooks. Do not directly write runtime rules.
- Caller wiring: add/edit/remove callbacks retain group identity and revalidate
  current profile/selection. Required-parameter drafts stay unsaved until complete.
- Row order: include patterns, include filters, include FCO markers, then the
  Exclusions divider followed by exclude patterns, exclude filters and exclude
  FCO markers. Filters combine with patterns and markers using Include OR and
  Exclude vetoes.
- Save timing: **+ Add Filter** creates an unsaved draft. Selecting a name-only
  filter saves it immediately; the selected-character filter shows a roster
  dropdown to the right and saves only after a character is selected. The saved
  summary is clickable to reveal both dropdowns again, without a separate edit
  button; retain the old selection until a replacement is chosen, then save and
  collapse the row. Incomplete drafts do not affect matching. Changes to a saved
  filter take effect immediately; ESO writes SavedVariables to disk on logout or
  `/reloadui`. Verify the side-by-side controls fit with long names and localization.
- Labels: show category-prefixed names where applicable in the filter dropdown
  and clear, shorter standalone labels in closed rows; keep the PVP names as shown
  in the catalogue. The selected-character row reads
  `Crafted by ...` while editing and `Crafted by <character>` when saved.
- State: draft rows belong to the editor visit; selected character parameters
  belong to persisted conditions. Retain unavailable saved selections visibly,
  in red and with an "unavailable" label.
- Preservation/errors: unsaved name/marker edits survive row refresh; no deletion
  or hidden defaults for an unavailable external character/capability.
- Verification: extend existing GroupEditor tests for immediate name-only saves,
  incomplete and completed character drafts, reopening and changing a saved
  selection, include/exclude row ordering, matching refresh, mutations, recycled
  rows, profile switches, unavailable-selection presentation and undo; actual
  XML/editor rendering remains UAT.

### Task 5: Refresh consumers and invalidate active transfer membership

- Depends on: Tasks 2-3; final UI acceptance also depends on Task 4.
- Spec coverage: AC8-AC11.
- Files/methods:
  - `Banking\BankTransfers.lua`: include the saved/resolved semantic filter
    configuration in `TransferRuleMembership`; retain `GroupTransferStillValid`.
    Do not snapshot volatile facts or compiled closure identity as configuration.
  - `Tracking\ItemTrackerPanel.lua`, `Tracking\ItemDatabase.lua`,
    `Core\Events.lua` and scanning paths: wire the verified metadata mutation events
    into existing affected-slot reconciliation and coalesced redraw hooks.
  - `Tracking\AutoCategoryIntegration.lua`: keep `MatchesRule` on the shared entry
    point and route rule/context mutations through existing reconciliation hooks.
- Caller/data flow: condition edits invalidate compiled rules and membership;
  item mutations invalidate only the appropriate item/pass facts and affected
  consumers. Matching-item quantity or location changes can also change a
  different writ's readiness and must refresh its membership. Storage open/close
  changes the available stock and writ set and must refresh affected membership.
  Profile/context changes resolve current-character checks anew.
- Preservation/errors: no speculative permanent polling loop; do not assume stack
  changes are the only metadata events. Keep current transfer confirmations,
  cancellation, notification quieting and compatibility-row eligibility.
- Verification: focused `GroupTransferTests.lua`, `TrackerPanelTests.lua` and
  existing AutoCategory tests for parity, same-quantity changes and edits during
  an in-flight transfer; safe synthetic burst regression.

### Task 6: Documentation, review and acceptance

- Depends on: Tasks 1-5.
- Spec coverage: AC1-AC11.
- Files: approved spec/plan, `Project\Publishing\Source Documents` readme/manual/
  changelog, `Project\Tasks\TODO.md` and actual test evidence.
- Changes: document only the delivered checks and exact combination/availability
  behavior. Use the changelog's player-facing headline/feature highlights and
  separate other/technical changes, not a list of development iterations.
- Verification: focused existing runner commands first, full suite when integration
  warrants; independent code review; approved backed-up migration and item checks.
  Do not copy D12's successful results into this feature's evidence.

## Verification and acceptance mapping

| Spec criterion | Tasks | Required evidence | Actual result |
|---|---|---|---|
| AC1-AC4 | 1, 3 | Verified API catalogue and exact combination/creator/alliance/unknown truth tables. | PENDING |
| AC5-AC6 | 2, 4 | Editor/lifecycle tests and real selection/draft/reload/profile observations. | PENDING |
| AC7 | 2, 6 | Actual older-reader refusal before mutation; safe real older-backup migration UAT. | PENDING |
| AC8 | 3, 5 | All-consumer parity, same-count metadata changes and active transfer revalidation. | PENDING |
| AC9 | 3, 5 | Zero new reads for unfiltered groups; at most one required fact read per item/pass. | PENDING |
| AC10 | 2-6 | Existing compatibility and virtual-group regressions remain passing. | PENDING |
| AC11 | 1, 3, 5 | Independent writs, available-storage quantities and open/close/item-change refresh; real craft/storage checks. | PENDING |

Use `python Project\Tests\Run-RuleTests.py --test-filter "<focused regex>"`,
then the existing full runner if warranted. No build/linter or new dependencies
are proposed. Offline tests compile addon Lua 5.1 and inspect actual XML; they
must not touch live inventory or SavedVariables.

## Independent plan review

Reviewer and reviewed spec/plan revision: PENDING.
No review requested yet; product/API questions must be resolved first.

## Approvals

- Document preparation: authorized by Tim on 2026-11-29.
- Explicit spec approval and revision: PENDING.
- Explicit plan approval and revision: PENDING.
- Explicit GO to code: PENDING.
- Branch: planning remains on main; reconsider a feature branch before substantive
  schema/runtime implementation, with Tim's approval. No branch switch authorized.

## Implementation record, review and handoff

- Runtime implementation: not started.
- Independent code review, tests and retained evidence: PENDING.
- Approved in-game/migration scope and actual results: PENDING.
- Feature acceptance, completed-work/archive closeout: PENDING.
- Commit/merge authorization for D9: PENDING.
- Release: separate process; not authorized by this planning request.
