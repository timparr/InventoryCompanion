# Debug Panel: feature spec

Status: DRAFT - not approved
TODO item: [F17, Debug Panel](../../../Tasks/TODO.md)
Owner: @Tim-P
Updated: 2026-12-01
Implementation plan: PENDING

## Overview / proposed changelog text

This is a draft idea, not shipped behavior.

- **A dedicated Debug Panel.** The Debug Key toggles a panel containing buttons
  for debug commands. The panel stays open until toggled closed. In future, it
  could also provide a place to view logs.

## Open questions

| ID | Question | Blocking phase and why |
|---|---|---|
| Q1 | Which debug commands should have buttons, including the current Debug Key tests? | Spec: define the initial command set. |
| Q2 | What should the panel look like, and where should it appear? | Spec: agree the layout and positioning. |
| Q3 | Should its open state or position persist across reloads or sessions? | Spec: define persistence and defaults. |
| Q4 | How should commands that modify data or move items be presented and confirmed? | Spec: preserve safety and explicit consent. |
| Q5 | Should global panel visibility affect this panel? | Spec: define interaction with the separate global visibility feature. |

Follow the [feature development process](../../../Processes/FeatureDevelopment.md).

## Scope and non-goals

- Explore a persistent Debug Panel toggled by the Debug Key, with buttons for
  debug commands.
- Log viewing is a future possibility, not a specified part of the initial panel.
- This work is separate from the smaller
  [Quieter Panels and Quick Controls](<../../Archive/QuieterPanelsAndQuickControls/001 QuieterPanelsAndQuickControls - Specification.md>)
  feature set.

## User experience and behavior

The Debug Key opens and closes the panel instead of immediately running the
current test suite. The panel remains open until toggled closed and provides
buttons for debug commands. The exact commands, layout and persistence beyond
that interaction remain open.

## Preservation and compatibility

Existing diagnostic capabilities and their safety confirmations must remain
available. Saved-data and profile implications require assessment before
implementation; no persistence format has been chosen.

## Acceptance criteria

Precise criteria are pending the command, layout and persistence decisions
above. Verification must cover the Debug Key toggle, chosen commands and their
existing safety behavior.

## Options and product decisions

| ID | Options and trade-offs | Recommendation | Agreed decision and evidence |
|---|---|---|---|
| D1 | Immediate Debug Key test run versus a panel of command buttons. | Panel for discussion. | Tim requested the key toggle a persistent panel with command buttons; exact commands remain open. |
| D2 | Initial command panel versus log viewing. | Discuss the initial panel first. | Tim suggested logs as a possible future use. |

## Feasibility notes

The current [Debug Key handler](../../../../Core/Init.lua) runs tests and
transfer diagnostics directly. Changing it to toggle a panel needs a separate
way to access the selected diagnostics.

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
