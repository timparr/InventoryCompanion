# Quieter Panels and Quick Controls: feature spec

Status: DRAFT - not approved
TODO items: [C1, D5, F8, F15, F17 and F18](../../../Tasks/TODO.md)
Owner: @Tim-P
Updated: 2026-11-28
Implementation plan: [002 QuieterPanelsAndQuickControls - Implementation Plan.md](<002 QuieterPanelsAndQuickControls - Implementation Plan.md>)

## Overview / proposed changelog text

Draft wording; these changes have not shipped and the defaults remain proposals.

- **A calmer first run.** New profiles start with less item-tracker clutter and
  fewer routine pickup notifications. Initial HUD panels are spaced apart
  instead of starting on top of each other. Existing settings and positions stay
  unchanged.
- **Start with collapsed groups.** An optional Item Tracker setting starts
  categories collapsed on login or UI reload. Expand them normally while playing.
- **Show or hide the Currency Summary Panel.** A master control hides the panel
  without clearing selected resources, changing notifications, or hiding
  standalone progress bars.
- **Run diagnostics without typing commands.** The Debugging settings provide
  named shortcuts to existing diagnostic routines. Actions that create test
  groups remain separate and require their existing confirmations.
- **Tracker toolbar shortcuts.** Put common tracker controls within easy reach,
  including show/hide-empty and a proposed all-bank mode.
- **Hide all HUD panels together.** A shared control temporarily hides the addon
  overlays without losing individual panel choices, with a restore control
  available even while all panels are hidden.

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).
The author approved the original four-item bundle for document drafting, then
added C1 and D5 provisionally on 28 November. Either may be removed during spec
discussion. This does not approve unresolved behavior or authorize coding.

## Open questions

| ID | Question | Blocking phase and why |
|---|---|---|
| Q1 | Which built-in groups should notify/show by default, should empty tracker items be hidden, and should new groups start collapsed? | Spec: "less noisy" needs an exact default matrix, including chat versus HUD alerts. |
| Q2 | Should collapse-on-login be enabled for new profiles, and should switching profiles also apply it? | Spec: distinguish startup behavior from restoring a profile during play. |
| Q3 | Where should the currency toggle be reachable while the panel is hidden: LAM only, a keybind, or a tracker context-menu action too? Should the settings preview ignore it? | Spec: a hidden panel cannot expose its own restore control. |
| Q4 | Which diagnostic shortcuts are wanted beyond the existing Debug Key suite, and is a copy action needed as well as printed/persisted output? | Spec: agree a small fixed list rather than a general script runner. |
| Q5 | Is an 8-pixel gap acceptable for the initial layout, and what should happen on screens too small to fit the initial panels? | Spec/plan: non-overlap must have a defined viewport boundary and overflow behavior. |
| Q6 | Which toolbar buttons are wanted, and what exactly does "all-bank" show or change? | Spec: distinguish a temporary display mode from saved per-item/group location choices. |
| Q7 | Which overlays does global hide cover, how is it restored while all panels are hidden, and does it persist across reload/profile switches or override settings preview? | Spec: agree global hiding lifetime, restoration and interaction with individual visibility controls. |

## Scope and non-goals

- F18: quieter defaults for genuinely new profiles and better initial positions
  for the tracker, currency panel and enabled standalone resource bars.
- F8: optional startup collapse behavior, without removing normal expand/collapse.
- F15: a currency panel master visibility control.
- F17: a small fixed set of diagnostic shortcuts using existing routines.
- C1: tracker toolbar shortcuts, provisionally included for spec discussion.
- D5: global HUD panel show/hide, provisionally included for spec discussion.
- No changes to rule matching, banking/transfers, AutoCategory ordering, or
  notification timing/aggregation. Diagnostic warnings must not be muted by
  quieter pickup defaults.
- No combat suppression, gamepad redesign, interactive
  placement wizard, general script execution, or broad editor redesign.
- Recovery/investigation of the missing DEV settings is separate. Better defaults
  must not be presented as a fix for that data-loss incident.

## User experience and behavior

### Quieter defaults and first placement

Proposed starting point for discussion: turn routine built-in pickup notifications
off, hide empty tracker entries, and start newly created groups collapsed.
No change to custom item notification choices or diagnostic alerts is proposed.
The exact built-in show/notify matrix is pending Q1.

Initial placement uses the actual initial visible panel sizes. Proposed order:
tracker, currency panel, then resource bars in their existing order, with an
8-pixel gap. The arrangement must keep visible rectangles inside the viewport
when they fit; the small-screen policy remains Q5. Disabled panels must receive
usable initial positions when first enabled without relocating existing panels.
This is initialization, not continuous auto-arrangement when panels grow.

Never treat coordinates equal to an old default as evidence that a user has not
chosen them. Existing normal and per-character scene positions are retained.
No new global "reset everything" action is included.

### Collapse on login

Add "Start Categories Collapsed" to Item Tracker settings. Existing profiles
default to off. When enabled, the initial tracker display starts with all groups
collapsed; manual expansion remains available for the rest of the session.
Routine scans, pickup refreshes and scene changes must not repeatedly collapse
groups. Do not overwrite saved expansion preferences merely to apply the startup
display. Reload/login re-applies the option. New-profile default and profile-switch
behavior remain Q2.

### Currency panel master visibility

Add "Show Currency Summary Panel", initially on for existing profiles. Off hides
the entire currency panel while preserving resources, order, columns and position.
Notifications and standalone bars remain independent. Turning it back on restores
the normal selected-resource display; an empty selection stays empty rather than
receiving invented resources. Existing scene visibility rules still apply.
Control placement and the existing settings-preview exception remain Q3.

### Debugging shortcuts

Recommended minimum: "Run Diagnostic Tests" invokes the existing Debug Key suite
(`verbose copy autocategory`). Any additional buttons must name their purpose
and use an existing bounded diagnostic entry point; Q4 remains open.
Print/persist results through the established test-report mechanism. Explain that
reload/logout writes reports to disk. Do not promise a clipboard action unless
an approved supported implementation is established.

Keep test-group creation buttons distinct from read-only diagnostics and retain
their existing confirmations and dependency readiness conditions. No automatic
test execution on login, inventory transfers, or diagnostic-log clearing.

### Tracker toolbar shortcuts (provisional C1)

Expose the agreed controls on the tracker without requiring its context menu.
Show/hide-empty must use the same setting and behavior as the existing menu.
Toolbar state must reflect changes from other controls and profile switches.
Do not introduce a second zero-filter preference.

All-bank is included for discussion, but its meaning and persistence are Q6.
Do not assume that it should rewrite each item's or group's bank flag. Retain
existing matching, totals and location selections unless explicitly agreed.

### Global HUD visibility (provisional D5)

Offer the shared show/hide action from panel context menus, with an independent
restore route while all overlays are hidden. Proposed behavior is a session-only
visibility override for the tracker, currency panel and standalone resource bars.
Restoring reveals only panels eligible under their individual settings and
existing scene rules; it must not enable previously disabled panels.

Notifications, inventory scanning and saved positions remain unchanged. The
global action must coexist with F15's currency master control, not rewrite it.
Covered overlays, lifetime, restore access and preview policy remain Q7.

## Preservation and compatibility

Settings belong to the currently selected account-wide or character profile
unless a decision explicitly changes ownership. Existing show/notify choices,
effective inherited built-in defaults, saved group expansion preferences, resource
selections and every panel position must survive migration and reload.

Changing built-in defaults can affect sparse saved overrides even without changing
their stored fields. Preserve old effective choices explicitly before adopting
new defaults. Distinguish recognized existing profiles from genuinely new ones
at the validated loading boundary.

The plan must assess all new fields, schema migration and older-build rejection.
Do not test changed data on normal DEV/release settings until downgrade safety is
verified. No new dependency or DEV-only behavior is proposed; Lua 5.1 remains required.

## Acceptance criteria

| ID | Required observable result | Verification and environment |
|---|---|---|
| AC1 | A genuinely new profile gets exactly the agreed show/notify/empty/expansion defaults; existing profiles retain their old effective values. | Offline migration/default matrix tests; approved in-game fresh-profile check. |
| AC2 | Initial visible panel rectangles do not intersect and have the agreed gap, within the viewport when they fit. Enabling a previously disabled panel does not move saved panels. | Offline geometry cases with variable sizes; in-game fresh setup and late enablement at agreed viewport/UI scales. |
| AC3 | Existing normal and scene positions are unchanged after migration, login, profile switch and reload. | Offline all-profile comparison plus backed-up in-game migration. |
| AC4 | Startup collapse applies once at the agreed startup/profile boundaries, permits manual expansion, survives normal refreshes, and leaves saved expansion preferences unchanged. | Focused tracker tests and in-game login/reload/expand/pickup/profile-switch checks. |
| AC5 | Currency master off hides the panel; on restores eligible selected cells. Resources, ordering, position, notifications and bars are unchanged; restoration works while hidden. | Offline visibility/profile tests and in-game toggle/scene/preview checks under Q3's agreed policy. |
| AC6 | Each agreed diagnostic button calls the correct existing routine, reports real results and performs no unconfirmed mutation. | Stubbed callback tests; safe in-game diagnostic execution and persisted report inspection. |
| AC7 | All profiles migrate non-destructively; malformed fields are reported; older supported readers reject new-schema data without changing it. | Offline schema/downgrade tests and approved migration from an actual older-schema backup. |
| AC8 | Toolbar actions follow the agreed all-bank semantics and reuse the existing empty-item setting; selected states stay synchronized after menu/settings/profile changes. | Offline action/state tests and in-game toolbar/row-layout checks after Q6 is resolved. |
| AC9 | Global hide suppresses exactly the agreed overlays; the independent restore route works with all panels hidden and restores only individually eligible panels. Notifications, panel choices and positions are unchanged. | Offline combined global/individual visibility tests and in-game scene/reload/profile/preview checks under Q7's agreed policy. |

## Options and product decisions

| ID | Options and trade-offs | Recommendation | Agreed decision and evidence |
|---|---|---|---|
| D1 | Quiet new defaults versus changing existing users' choices. | New profiles only; preserve existing effective values. | Preservation included in the author-approved drafting basis; exact defaults PENDING Q1. |
| D2 | Startup-only collapse versus permanently rewriting expansion flags. | Runtime startup display override; preserve stored preferences. | PENDING Q2. |
| D3 | LAM-only currency control versus additional quick access. | LAM checkbox plus one quick restore route if requested. | PENDING Q3. |
| D4 | Named diagnostic buttons versus a script runner. | A small named list, starting with the Debug Key suite. | PENDING Q4. |
| D5 | Static offsets versus first placement based on measured dimensions. | Measured initial placement, not continuous rearrangement. | PENDING Q5. |
| D6 | Toolbar shortcuts to existing actions versus new stored filter modes. | Reuse existing empty-item state; define all-bank before choosing its representation. | Provisionally included by author; behavior PENDING Q6. |
| D7 | Global saved visibility changes versus a temporary override. | Session-only override plus an independent restore control; preserve individual choices. | Provisionally included by author; behavior PENDING Q7. |

## Feasibility notes

The current tracker/currency offsets and resource offsets share a left edge;
normal-context placement does not resolve collisions. Existing scene displacement
logic offers geometry prior art but is not itself an approved first-run policy.
The currency panel has no master visibility setting. Tracker clicks currently save
`isExpanded`, so startup collapse needs a separate runtime concern. The Debug Key
already calls the requested test suite. See the plan for inspected source locations.

## Near-miss candidates

Selection is based on size, coherence and risk, not age. On 28 November the author
requested consideration of all small TODO changes. C1 and D5 were subsequently
included provisionally; the remaining entries are a triage shortlist, not
implementation scope. Size
estimates are provisional until the selected paths are investigated.

### Other plausible small additions

| TODO | Assessment | Fit with this bundle |
|---|---|---|
| F2, Summed character/bank currency balances | Potentially a bounded display option. Must handle account-wide currencies without double counting and define location availability. | Useful small currency enhancement, but less directly related to quieter panels. |
| F5, Currency location badges | Potentially a small visual change; readability at compact sizes needs in-game assessment. | Suitable optional polish; no new matching or transfer behavior. |
| F9, Editor font size | Potentially small if a single existing text style can be adjusted safely; input layout and clipping still need inspection. | Accessibility polish, but the TODO records no confirmed remaining font problem. |
| F12, Per-character tracker placement | Narrow visible change, but migration/ownership across account and character profiles needs careful definition. | Adjacent to F18; not assumed trivial just because only one panel is involved. |

C1 and D5 are now provisional scope, not near-misses. Consider F5 as optional
visual polish in a later scope discussion. Keep F2, F9 and F12 available rather
than excluding them because they are older; they remain unselected.

### Potentially small after investigation, not ready to bundle

- **D6, Consolidated Gained Messages:** closest fit for quieter notifications, but
  it changes buffering, message timing and burst behavior for existing users.
  Keep it separate rather than expanding a defaults-focused change.
- **F10, Craft-Bag Stow Tracker Refresh:** potentially a small fix, but needs a
  reproduction and root-cause investigation first.
- **F6, Pickup highlighting:** small-looking visual change with refresh/recycled-row
  lifecycle concerns; define duration and burst behavior before estimating.
- **F7, Open on pickup:** changes expansion and manual-choice behavior across
  multiple matching groups; more than a default switch.
- **F11, Search debounce:** technically bounded, but no responsiveness problem
  has been reported. Do not add a delay without evidence of benefit.
- **E1, Shared utility migration; E3, Matching-helper review:** require checking
  existing helpers and demonstrated duplication/performance benefit; not
  user-facing quick fixes by themselves.
- **B4, Initial AutoCategory setup choice:** narrow UX issue but account/profile
  setup and saved-schema preservation make it a separate migration feature.

### Not small, stale, or explicitly shelved

- **B3, transfer audit; C3, per-interaction behavior; D1, restocking; D2, TTC;
  D3, sharing/storage; D7, chest indicators; D8, wardrobe; D9, virtual groups;
  D11, summary group totals; E2, naming overhaul; E4, modular settings; F3,
  resource editor; F13, combat controls; F14, gamepad review:** broader scope,
  dependencies, or substantial behavioral/testing decisions.
- **F16:** ongoing root-cause monitoring, not an unspecified quick fix.
- **F4 and G's D10:** shelved broader layout work; do not revive implicitly.
- **B5 and F1:** completion-status cleanup candidates. Craft-bag partial actions
  are present in the current context menus and currency grid columns already
  have a settings control; reconcile their stale TODO wording with acceptance
  records rather than implementing them again.
- **Unnumbered in-addon help:** a content/UI feature unless deliberately narrowed
  to a small agreed set of help text.

Nonselected items remain in the master TODO. This assessment does not alter
their acceptance status or authorize implementation.

## Independent spec review

Reviewer: PENDING
Reviewed document revision/source identity: PENDING
Review waits for blocking product questions to be resolved.

| Finding | Evidence | Tim's decision (if needed) | Resolution / re-review |
|---|---|---|---|
| Not yet reviewed | No review performed | PENDING | PENDING |

## Approvals and acceptance

- Product discussion agreement: initial four-item drafting scope agreed
  2026-11-28; C1 and D5 added provisionally for spec discussion the same day.
  Detailed behavior PENDING; either addition may be removed during discussion.
- Explicit spec approval: PENDING
- Feature acceptance: PENDING
- Actual acceptance evidence and disclosed limitations: PENDING

Spec approval does not authorize coding.
