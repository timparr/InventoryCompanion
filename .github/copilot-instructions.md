# Copilot instructions

InventoryCompanion is an Elder Scrolls Online (ESO) addon written in Lua 5.1 with XML UI. This checkout is the single installation, using release names: folder and manifest `InventoryCompanion`, settings global `InventoryCompanion_SavedVariables`. There is no runtime development-mode flag; diagnostics and test behavior are shared.

`AGENTS.md` holds the project rules for every task; the key points are repeated below.

For shared process guidance, use `C:\Git\ESOAddonDevelopment\Processes\README.md`, which links to feature-development and release processes; do not skip discussion, review, and approval gates.

## Build, test, lint

There is no build or linter; the addon runs inside the ESO client.

- **Offline tests** (run from the MAS root; Lua 5.1 via `lupa`, matching ESO):
  ```powershell
  python -m pip install lupa
  python .\AddOns\InventoryCompanion\Tests\Run-RuleTests.py
  python .\AddOns\InventoryCompanion\Tests\Run-RuleTests.py --test-filter "<regex>"   # single/matching tests
  python .\AddOns\InventoryCompanion\Tests\Run-RuleTests.py --item-editor-only
  python .\AddOns\InventoryCompanion\Tests\Run-AutoCategorySpike.py                   # isolated AutoCategory spike
  ```
  `Run-RuleTests.py` first asserts XML structure (control names/anchors in `Tracking\*.xml`), compiles every `.lua` file, then loads addon files and `AddOns\InventoryCompanion\Tests\*Tests.lua` into stubbed Lua runtimes. It also uses installed PowerShell 7 (`pwsh`) to exercise the actual packaging identity converter without staging. Offline tests must never touch live saved variables.
- **In-game tests:** Run the Debug Key autotests in DEV before Stage and record the pass rate and runtime identity. `/ictest [verbose] [veryverbose] [copy]` runs the `Core\Tests.lua` + `Core\RuleTests.lua` diagnostics and performance checks. Other debug commands: `/icclean`, `/icbankitems [1-20]`, `/icactest ...`.
- **Release:** `Release Tools\PackageRelease.ps1 -Action RuntimeIdentity|Stage|Finalize|Cancel|Backup`; follow `C:\Git\ESOAddonDevelopment\Processes\README.md`. After Stage, skip repeated Debug Key tests and ordinary transfers only if the staged runtime identity matches the tested DEV identity. `AddOnVersion = major*10000 + minor*100 + patch`; keep manifest `## Version`/`## AddOnVersion` and the runtime version in sync. Update `Project\Publishing\Source Documents\Changelog.bbcode` from the actual changes before recommending a version.

## Architecture

- `InventoryCompanion.txt` is the manifest and defines **load order** (no `require`); read the order there. XML templates come before the Lua that uses them, and a file that fetches names from a part's table at its top comes after that part. All files share one global `InventoryCompanion` table. New files must be added to the manifest in the right position.
- **Core/** – start-up (`Init.lua`), what valid saved settings look like (`SettingsChecks.lua`), loading and upgrading them (`SettingsUpgrade.lua`), the profile in use (`CurrentSettings.lua`), constants, settings (LibAddonMenu-2.0, required), inventory scanning, event registration, in-game tests. `Changes.lua` tells panels that something changed: code that changes data calls `this.Changes.Announce(topic)`, and a panel signs up in its own file with `this.Changes.SignUp(topic, callback)`. Data and background code never calls a panel or touches its window; only `Events.lua` and `PanelLayout.lua` direct panels. `this.UpdateEventRegistry()` comes after the announcement. `Tests\List-PanelCalls.py` in `ESOAddonDevelopment` checks this.
- **Banking/** – storage transfers, one file for each kind: topping up house chests (`ChestMerging.lua`), groups (`GroupTransfers.lua`), the item menu (`ItemMenuTransfers.lua`) and the guild bank (`GuildBankTransfers.lua`). `TransferState.lua` lets only one run at a time. Also the Quick Transfers window (`ItemTransfersPanel.lua`) and the resource progress bars.
- **Tracking/** – groups (`Groups.lua`), changes to them (`GroupEditing.lua`), profile copies and undo (`ListsAndUndo.lua`), which items belong to which group (`ItemMatching.lua`), announcing gained items, currency and bag space (`Notifications.lua`), what the player chose to show in the Summary panel (`CurrencyChoices.lua`), the item tracker and the Summary panel (`ItemTrackerPanel.lua`, `CurrencyPanel.lua`), the multi-tab edit window (`EditPanel*Tab.lua/.xml`, coordinated by `EditPanelTabManager.lua`; the patterns, markers and filters of the Groups tab are in `EditPanelGroupsTabPatterns.lua`), and the optional **AutoCategory** integration (declared via `OptionalDependsOn`): its state and errors (`AutoCategoryState.lua`), the groups as AutoCategory knows them (`AutoCategoryGroups.lua`), their order (`AutoCategoryOrder.lua`), bringing AutoCategory in line (`AutoCategorySync.lua`), reports and test tools (`AutoCategoryReports.lua`), and the windows for set-up, repair and reset (`AutoCategoryWindows.lua`).
- For load ordering and AutoCategory integration, start with `AddOns/InventoryCompanion/Archived Plans/FeatureSpecs/AutoCategoryIntegration.md` in the `ESOAddonDevelopment` repo; it consolidates final behavior and links archived plans and spike/dependency contracts. Consult them before repeating research.
- `generated-eso-api\` (git-ignored) holds LuaLS ESO API stubs for the editor only (`C:\Git\ESOAddonDevelopment\AddOns\InventoryCompanion\DevDocs\UpdateESOApiLibrary.ps1`); never add them to a manifest.

## Conventions

- **Fail hard, fail fast.** Don't nil-guard, early-return, or add fallbacks for addon-owned functions/state; call them directly so defects throw at the root cause. Guard only at boundaries: ZOS APIs, other addons/libraries, and **saved variables** (users edit them; validate/normalize on load, preserve unrelated data, report malformed values).
- **Saved-variable schema:** use at most one bump per release; do not bump again for further development changes. Validate and migrate all profiles before ZOS constructors, and test older released builds reject incompatible data without mutation. For older DEV builds at the same schema, verify safe preservation or rejection before reuse; otherwise restore a compatible verified backup. DEV and release settings globals are separate.
- Lua 5.1 only: `xpcall` doesn't forward extra args (wrap in a closure); no `goto`, integer division, or bitwise operators.
- Prioritize in-game tests for rule matching/overrides and safe synthetic inventory-burst performance checks that never mutate live inventory or saved variables.
- Publishing text (readme, manual, changelog, features) uses BBCode with `.bbcode` extensions (see the shared process index above for ESOUI formatting); changelog entries use BBCode headings/lists, not Markdown.

## Workflow

- Ask questions conversationally in chat, not via forms/question dialogs.
- Check the current branch before recommending a new branch; don't switch branches without approval.
