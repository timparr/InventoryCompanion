# Setting up in-game tests

Follow the applicable feature or release process. Read-only scan tests do not
require separate approval; acceptance and release gates still apply. Identify
and separately approve actions that change live inventory or normal-profile
SavedVariables. Diagnostic reports may be recorded as described below.

The normal Debug Key and `/ictest` show one completion line with the pass count
in chat and on the HUD. Complete diagnostics are retained in memory, including
Quick Transfers details; the Debug Key also includes AutoCategory diagnostics.
Use `/ictest verbose` or `/ictest veryverbose` for full chat output. Report-save
failures are displayed explicitly. Reload or log out to persist the report;
a crash does not save in-memory diagnostics.

## Temporary investigations

Use the Debug Key for temporary investigations. If setup is needed, the
first press can display instructions and arm the investigation; the second
runs it once. Otherwise, run it directly. For an armed investigation, keep
the state in memory only and clear it before running so an error cannot leave
the key armed. Report an incorrect context or diagnostic failure explicitly.
Do not add investigation buttons to settings.

The retained AutoCategory bank investigation is an exception: use
`/icbankinvestigation` at a personal bank. It asks for confirmation and does
not intercept the Debug Key.

For results that need to be read outside the game, append a report using
`DiagnosticLog.RecordTestReport`. Tell the tester to `/reloadui` or log out to
persist it; do not ask them to copy chat output. This intentionally writes to
the separate diagnostic SavedVariables and its bounded history retains the
latest 10 reports. Do not clear existing reports.

Remove temporary investigation controls and code when the investigation is
finished, unless their retention is separately agreed.
