# Copilot instructions

InventoryCompanion is an Elder Scrolls Online (ESO) addon written in Lua 5.1 with XML UI. This checkout is the **DEV** installation (`InventoryCompanion_DEV.txt`); a sibling `InventoryCompanion` folder holds staged/released builds. Both share the runtime namespace (`InventoryCompanion`), but settings use separate saved globals: DEV `InventoryCompanion_SavedVariables_dev`, release `InventoryCompanion_SavedVariables`. Staging substitutes literal addon and settings names in `Core/Init.lua` and the matching manifest declaration. There is no runtime DEV-mode flag; diagnostics and test behavior are shared.

`AGENTS.md` holds the project rules for every task; the key points are repeated below.

Before starting a task, check [Project/Processes](../Project/Processes/README.md) for an applicable process. Follow [feature development](../Project/Processes/FeatureDevelopment.md) for spec/plan/code/review/acceptance and [release](../Project/Processes/Release.md) for publication; do not skip their discussion and approval gates.

## Build, test, lint

There is no build or linter; the addon runs inside the ESO client.

- **Offline tests** (Lua 5.1 via `lupa`; ESO runs 5.1, so don't use default `lupa`):
  ```powershell
  python -m pip install lupa
  python Project\Tests\Run-RuleTests.py
  python Project\Tests\Run-RuleTests.py --test-filter "<regex>"   # single/matching tests
  python Project\Tests\Run-RuleTests.py --item-editor-only
  python Project\Tests\Run-AutoCategorySpike.py                   # isolated AutoCategory spike
  ```
  `Run-RuleTests.py` first asserts XML structure (control names/anchors in `Tracking\*.xml`), compiles every `.lua` file, then loads addon files and `Project\Tests\*Tests.lua` into stubbed Lua runtimes. It also uses installed PowerShell 7 (`pwsh`) to exercise the actual packaging identity converter without staging. Offline tests must never touch live saved variables.
- **In-game tests:** Run the Debug Key autotests in DEV before Stage and record the pass rate and runtime identity. `/ictest [verbose] [veryverbose] [copy]` runs the `Core\Tests.lua` + `Core\RuleTests.lua` diagnostics and performance checks. Other debug commands: `/icclean`, `/icbankitems [1-20]`, `/icactest ...`.
- **Release:** `Project\Publishing\PackageRelease.ps1 -Action RuntimeIdentity|Stage|Finalize|Cancel|Backup`; follow `Project\Processes\Release.md`. After Stage, skip repeated Debug Key tests and ordinary transfers only if the staged runtime identity matches the tested DEV identity. `AddOnVersion = major*10000 + minor*100 + patch`; keep manifest `## Version`/`## AddOnVersion` and the runtime version in sync. Update `Project\Publishing\Source Documents\Changelog.bbcode` from the actual changes before recommending a version.

## Architecture

- `InventoryCompanion_DEV.txt` is the manifest and defines **load order** (no `require`): `Core\LoadCheck` → `Core\Init`, `Utils`, `Constants`, `ContextMenus`, `Settings`, `Scanning` → `Banking\*` → `Tracking\*` (XML templates before the Lua that uses them) → `Core\Events` → `Core\RuleTests`/`Tests`. All files share one global `InventoryCompanion` table. New files must be added to the manifest in the right position.
- **Core/** – saved-variable init and schema/migration (`Init.lua`), constants, settings (LibAddonMenu-2.0, required), inventory scanning, event registration, in-game tests.
- **Banking/** – automatic bank deposit/withdraw, stack restocking, currency transfers, resource progress bars.
- **Tracking/** – tracked item/group database (`ItemDatabase.lua`), item tracker and currency panels, the multi-tab edit window (`EditPanel*Tab.lua/.xml`, coordinated by `EditPanelTabManager.lua`), and optional **AutoCategory** integration (`AutoCategoryIntegration.lua`, declared via `OptionalDependsOn`).
- For load ordering and AutoCategory integration, start with `Project\DevDocs\FeatureSpecs\AutoCategoryIntegration.md`; it consolidates final behavior and links archived plans and spike/dependency contracts. Consult them before repeating research.
- `generated-eso-api\` (git-ignored) holds LuaLS ESO API stubs for the editor only (`Project\DevDocs\UpdateESOApiLibrary.ps1`); never add them to a manifest.

## Conventions

- **Fail hard, fail fast.** Don't nil-guard, early-return, or add fallbacks for addon-owned functions/state; call them directly so defects throw at the root cause. Guard only at boundaries: ZOS APIs, other addons/libraries, and **saved variables** (users edit them; validate/normalize on load, preserve unrelated data, report malformed values).
- **Saved-variable schema:** use at most one bump per release; do not bump again for further development changes. Validate and migrate all profiles before ZOS constructors, and test older released builds reject incompatible data without mutation. For older DEV builds at the same schema, verify safe preservation or rejection before reuse; otherwise restore a compatible verified backup. DEV and release settings globals are separate.
- Lua 5.1 only: `xpcall` doesn't forward extra args (wrap in a closure); no `goto`, integer division, or bitwise operators.
- Prioritize in-game tests for rule matching/overrides and safe synthetic inventory-burst performance checks that never mutate live inventory or saved variables.
- Publishing text (readme, manual, changelog, features) uses BBCode with `.bbcode` extensions (`Project\Processes\References\ESOUIFormatting.md`); changelog entries use BBCode headings/lists, not Markdown.

## Workflow

- Ask questions conversationally in chat, not via forms/question dialogs.
- Check the current branch before recommending a new branch; don't switch branches without approval.
