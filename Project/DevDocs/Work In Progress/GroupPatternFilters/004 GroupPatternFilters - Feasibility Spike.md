# Additional Group Filters: feasibility spike and test plan

Status: DRAFT - investigation and test execution not authorized
Date: 2026-11-29
TODO item: [D9](../../../Tasks/TODO.md)
Spec: [001 GroupPatternFilters - Specification.md](<001 GroupPatternFilters - Specification.md>)
Provisional plan: [002 GroupPatternFilters - Implementation Plan.md](<002 GroupPatternFilters - Implementation Plan.md>)
Prior evidence and alliance IDs: [003 GroupPatternFilters - Local Feasibility Research.md](<003 GroupPatternFilters - Local Feasibility Research.md>)

## Purpose and outcome

Find the actual APIs, contexts, events and data needed to implement every
selected filter. Record evidence and limitations before finalizing the
implementation plan. A promising API or another addon's source is not proof
that a complete filter works in IC.

The spike is planning only. A test plan or a favorable result does not approve
the spec, authorize production code or authorize in-game actions. Return to Tim
if a requested behavior cannot be supported instead of silently changing scope.

## Filter inventory and current evidence

**Existing logic** means IC already performs the basic comparison in another
feature, not that the new filter is implemented. **API evidenced** means source
shows a relevant API or data, but its complete behavior and contexts are untested.
**Investigate** means the required matching or data is not yet demonstrated.
No D9 filter has passed end-to-end testing.

| Filter | Current evidence | Spike tests |
|---|---|---|
| Crafting: Created by me | Existing creator/current-character comparison; filter integration untested. | S1, S5 |
| Crafting: Created by my account | API evidenced: item creator and roster names; scope/format unverified. | S1, S5 |
| Crafting: Created by selected character | API evidenced: creator names and roster IDs; identity/availability unverified. | S1, S5 |
| Crafting: Daily Writ Items | Candidate three-day item-ID catalog; coverage and levels unverified. | S2, S5 |
| Crafting: Master writ items | Investigate independent sealed-writ requirement matching for all craft types. | S3, S4, S5 |
| Crafting: Master writs ready to turn in | Investigate requirement matching, quantities and available-storage lifecycle. | S3, S4, S5 |
| Items: Bind on equip | API evidenced: item-link binding type. | S6, S5 |
| Items: Marked as junk | API evidenced: slot junk status. | S6, S5 |
| Items: Stolen | API evidenced: slot stolen status. | S6, S5 |
| Items: Treasures | API evidenced: item/specialized types; exact game classification unverified. | S6, S5 |
| PVP (My Alliance) | Agreed 42-ID catalog and current-alliance API; live values unverified. | S7, S5 |
| PVP (Not My Alliance) | Same catalog and API; unlisted/shared IDs must match neither filter. | S7, S5 |
| Tradeable: Bind on equip (tradeable) | API evidenced for binding, but actual trade restrictions remain unverified. | S6, S5 |
| Tradeable: Tradeable bind on pickup | API evidenced: temporary BoP tradeability check; contexts unverified. | S6, S5 |

## Safety and evidence rules

- Inspect source and API documentation read-only first. Offline probes use Lua
  5.1 and isolated synthetic fixtures; they never read or write live
  SavedVariables or mutate live inventory.
- Before any in-game diagnostic, obtain Tim's separate approval for its exact
  scope. Prefer read-only observations of items already available. Explicitly
  identify any manual action that changes an item or inventory, and do not
  perform it without that approval. No automated inventory transfers, crafting,
  purchases, laundering, character changes or saved-variable mutations.
- Record client/API version, storage context, relevant input item properties,
  API inputs/outputs and expected versus actual results. An unavailable sample
  is **PENDING**, not a pass. Retain sanitized evidence without character names
  or other identifying information unless required and explicitly approved.
- Tests establish feasibility, not feature acceptance. Where APIs return missing,
  ambiguous or unsupported data, record that explicitly; do not treat it as a
  negative result that broadens an exclusion.

## Testing plan

### S1: Creator and character identity

**Question:** Can creator names and selected/roster identity be compared
reliably in all required contexts?

1. Trace IC's existing creator comparison and roster APIs; record signatures,
   formatting and whether a stable character ID resolves to a current name.
2. With approved existing samples from the current character, an alt and another
   creator, compare creator values with roster/current names in each available
   storage context. Record missing creators, capitalization and formatting.
3. Use isolated synthetic roster fixtures for renamed/deleted/unavailable
   selections and name collisions; confirm they do not silently select another
   character. Do not rename or delete live characters.

**Evidence needed:** sample-by-sample creator/roster values and match results,
selected identity availability, and any contexts that cannot supply the facts.
Roster-name matching is not independent proof of account ownership.

### S2: Daily writ catalog

**Question:** Does a maintainable item-ID catalog cover the regular three-day
cycle for all crafting levels without a creator restriction?

1. Cross-check candidate IDs and their cycle/craft/level coverage against
   available game data and installed prior art; identify gaps instead of assuming
   a third-party table is exhaustive.
2. Compare representative existing cycle items from multiple days, crafts and
   levels with non-cycle items, including items made by different creators.
3. Record IDs, expected and actual classification and uncovered craft/level
   cases. Do not claim full coverage from a few samples.

**Evidence needed:** a traceable catalog and coverage matrix, plus positive and
negative examples. Catalog maintenance and any missing evidence remain explicit.

### S3: Master-writ requirement matching

**Question:** Can each supported sealed writ be matched independently to
crafted items with all required properties, without another addon?

1. Identify public APIs and item-link data for each supported craft's writ
   requirements and output properties. Document exact fields, signatures,
   quantities and any reliance on localization.
2. For each craft, use representative sealed writs and candidate items:
   matching, one incorrect requirement at a time, and insufficient quantity.
   Include manually crafted items where available. Accepted quests do not
   substitute for sealed writ items.
3. Offline, exercise duplicate and overlapping writs against the same stock:
   each is evaluated independently, with no reservation. Record unsupported
   writ types or inaccessible requirement fields rather than guessing.

**Evidence needed:** per-craft requirement/field matrix, exact API observations,
positive/negative examples, quantity checks and gaps. No live crafting is needed
for an observation; missing samples remain pending.

### S4: Available storage and cross-item refresh

**Question:** Which bags are actually accessible in each context, and when must
matching results be refreshed?

1. Trace `GetItemTransferContext`, scanning and storage open/close/inventory
   events. Read-only observations in approved contexts should record bag IDs,
   accessibility and slot contents for backpack, regular/subscriber bank and
   an open house chest. Do not infer access to closed storage.
2. Offline, use synthetic bag snapshots to test combined quantities split
   across available locations, insufficient stock, inaccessible cached stock,
   duplicate/overlapping writs and accepted-quest exclusion.
3. Trace and, if separately approved, observe updates when storage opens or
   closes and a matching item changes location or quantity. Confirm the
   dependent writ is re-evaluated, not merely the changed slot. Record actual
   events; do not assume events fire.

**Evidence needed:** context/bag and event matrices, before/after inputs and
expected results, plus an implementable invalidation approach. Any manual
item movement requires specific approval.

### S5: Shared consumers, context and cost

**Question:** Are facts available and results consistent for tracking,
notifications, AutoCategory and transfers without excessive rescanning?

1. Trace link/bag/slot data and projection paths for each consumer. Record
   supported and missing contexts for each API; include same-ID items whose
   per-slot properties differ.
2. Use synthetic cases to compare Include OR / Exclude veto behavior across
   consumers and verify unavailable facts cannot broaden a result. Test active
   transfer revalidation when rule membership or dependent stock changes.
3. Measure a safe synthetic inventory burst and repeated matching with and
   without filters. Record scan counts, API calls and elapsed time, including
   the work triggered by one changed item affecting multiple writs.

**Evidence needed:** consumer/context truth tables, actual call/event traces
and measured costs. A concrete cache/index and invalidation design belongs in
the implementation plan only after these results are known.

### S6: Binding, tradeability, junk, stolen and treasure

**Question:** Do the APIs distinguish the intended properties, and which
additional trade restrictions or mutation events exist?

1. Inspect available API contracts and existing addon usage. Compare approved
   existing samples: bound/unbound BoE, eligible/ineligible temporary BoP,
   junk/non-junk, stolen/non-stolen, treasure/treasure map and ordinary items.
2. For BoE, distinguish binding type, current bound status and actual permission
   to trade; record every observed restriction and whether an API exposes it.
   Do not assume unbound means tradeable.
3. Record data availability across accessible bag contexts and event delivery
   for junk, stolen and binding changes. Any mark/unmark, laundering, equipping
   or other mutation requires separate explicit approval.

**Evidence needed:** per-sample expected/actual API outputs, context and
mutation-event coverage, plus explicit unknowns and unsupported restrictions.

### S7: Alliance catalog

**Question:** Do the recorded IDs and character-alliance API yield the agreed
results in supported contexts, independent of language?

1. Check all 42 recorded IDs against their source and, where available, game
   item links. Exercise every ID against each of the three synthetic current
   alliances. Verify the current-alliance API with approved real examples.
2. Verify Flaming Oil and an arbitrary unlisted ID match neither check. Test
   unavailable alliance as unknown rather than negating it into a match.
3. Record unavailable real alliance samples and catalog coverage as limitations;
   neither item-name matching nor quickslot validity is an alliance test.

**Evidence needed:** ID/alliance truth table, any live observations and
unverified entries. See the [recorded catalog](<003 GroupPatternFilters - Local Feasibility Research.md#alliance-specific-item-ids>).

## Results and handoff

| Test | Result | Evidence / issue |
|---|---|---|
| S1-S7 | PENDING | No spike tests have been executed. Prior source inspection is recorded in the research document. |

After testing, update each filter's status and attach actual evidence. Distinguish
confirmed feasibility, unsupported cases and unanswered questions. Feed the
results into the implementation plan, then follow independent plan review,
explicit plan approval and a separate GO before coding.
