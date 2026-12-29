# ESOUI Release Standards Review

## Review for release of InventoryCompanion
Status: [Approved for Release]
Reviewed (UTC): 2026-12-29T17:31:00Z
Reviewer: Claude (Claude Code), in sessions separate from the ones that wrote the code
Add-on: InventoryCompanion
Reviewed source: commit c5153079
Baseline review: approved v1.10.0 review, tag v1.10.0
Review mode: DELTA
Release version: 1.11.0
Release commit: cdf069375e6127f58af3a7f1567a765d9e20a576
Report location: ReleaseReview.md in the checkout root; Freeze packages the completed review
Review status: COMPLETE - no open findings

### Review scope

Everything that changed since v1.10.0 was reviewed, in three rounds: v1.10.0 to 1bc6ea20, then the fixes in 8c0d678b, then the fixes in 7452b7ab. One small fix from the in-game round followed, in c5153079, which has not had a separate review. The checks are ESOUI's own requirements, performance, and whether listeners stop when they are not needed.

### Checks performed and results

| Check | Changed | Result |
|---|---|---|
| **Package and installation:** Confirm the intended top-level add-on folder(s), matching manifest basenames, and every required runtime file at its intended path; Freeze verifies the release-named folder and manifest-listed files are included exactly once. | Yes | PASS: Freeze verified the single InventoryCompanion/ folder and required runtime files. |
| **Package and installation:** Exclude executables unless a documented ESOUI exception permits them; Freeze checks that hidden paths, version-control files, executables, and scripts are absent from the package. | Yes | PASS: Freeze verified hidden paths, version-control files, executables, scripts, and unrelated files are absent. |
| **Package and installation:** Required upload files are the ReadMe, Changelog, and ZIP file; Freeze verifies `ReadMe.bbcode`, `Changelog.bbcode`, and `ReleaseReview.md` are included and byte-verified in the ZIP. | Yes | PASS: Freeze verified ReadMe.bbcode, Changelog.bbcode, and ReleaseReview.md are present and byte-verified. |
| **Listing:** The description explains the functionality, lists the required dependency near the beginning and carries the AI disclosure. | Yes | See documentation review |
| **Uploader certifications:** The files are free of malware, the add-on is free of charge with no advertisements, and the uploader has the rights to all material. | No | Certified by @Tim-P |
| **Supported functionality:** No player movement, combat actions, skill casts or quickslot use, and no public chat is sent. | Yes | PASS: none found. |
| **Supported functionality:** Items move only through supported calls, and stop when the interaction ends. | Yes | PASS: Quick Transfers rechecks each item before moving it. Items without a TTC price never match Trash, Valuable or Jackpot. |
| **Supported functionality:** No external communication, and only Lua and XML are loaded. | Yes | PASS: TTC prices are read from the tables of the installed TTC add-on. |
| **Manifest and dependencies:** Correct format, files that exist, and guards for optional add-ons. | Yes | PASS: every listed file exists, there is no BOM and no line is over 301 bytes. TTC, AutoCategory and FCO ItemSaver are optional and guarded. |
| **Saved data:** Older settings convert without loss, and damaged data is handled. | Yes | PASS: a real 1.10.0 settings file was converted offline from version 16 to 17. Only the expected fields changed and a second run changed nothing. Damaged AutoCategory order data stops only that integration. |
| **Core behavior:** The changed paths and their callers work as documented. | Yes | PASS: the defects found in rounds 1 and 2 are fixed, and covered by offline tests. |
| **Events and lifecycle:** Listeners and timers stop when they are not needed. | Yes | PASS: the TTC availability timer runs only while TTC is enabled. The TTC Mode button's timer runs only while TTC is enabled with an inventory open, or while TTC Mode is active. The marker timer runs only while FCO integration is enabled. The new permanent listeners cost one check per loading screen and per window opened. |
| **User interface:** Settings, buttons and commands match the documentation. | Yes | PASS: the user manual was corrected to match. The inventory scene names used by the TTC Mode button exist in ESO's own interface code. |
| **Performance:** No expensive work runs repeatedly without need. | Yes | PASS: the repeating timers added run once a second and do only a light check. |

### Test results

- 612/612 synthetic tests passed
- 118/118 user driven unit tests passed
- UAT: PASS; runtime identity: 3D7C81F044BD9BCBB34436AB82A7BB475D80737A5368C41CA68BF675D6B1C1F7; Tim reports that everything looks fine after playing with his own settings, that his 1.10.0 settings came across properly, and that Turn Off for TTC works after the fix. The TTC group notification and Quick Transfers with a TTC group worked just before that fix, which touches only the Turn Off cleanup.

The AutoCategory fix was also run offline against the real code of AutoCategory 4.5.2 and 4.7.2.

### Summary

The review is complete with no open findings, and the in-game checks passed. Only the final package checks remain.


Final package verification passed.### Findings

- No open findings. Rounds 1 and 2 found defects that were fixed before release, including one where Turn Off could stop the add-on loading. Round 3 found nothing that blocks release.
- The in-game round then found that Turn Off did nothing for characters whose AutoCategory data has no Furniture Vault list. The same check is in 1.10.0. It is fixed, covered by an offline test, and was checked against the author's real AutoCategory data.
- Known limitation: group rows on the Summary Panel can briefly disappear during a rescan. This is left for a later version.
- Not checked: whether every icon offered in the new icon picker displays correctly in the game.

### Pending items


- None.
### Documentation review

| Document | Check | Result |
|---|---|---|
| `Project/Publishing/Source Documents/ReadMe-Header.bbcode` | Does it name the required dependency and include the AI disclosure? | PASS |
| `Project/Publishing/Source Documents/ReadMe-Body.bbcode` | Is the feature overview accurate and up to date? | PASS |
| `Project/Publishing/Source Documents/Changelog.bbcode` | Does it cover all changes since the last release, newest version first? | PASS |

### Version recommendation

1.11.0, agreed by the author: it adds features and keeps existing settings.

### Changes reviewed

- New: `Core/TamrielTradeCentre.lua`, `Tracking/TTCViewKeybind.lua`, `Tracking/TrackingSnapshot.lua`, `Tracking/IconPicker.lua` and `.xml`, `Tracking/IconPickerCatalog.lua`, `Tracking/IconTextureBounds.lua`.
- Renamed or removed: `Core/Scanning.lua` is now `Core/InventoryScanner.lua`. `Core/LoadCheck.lua` and `Tracking/PreparedScanning.lua` are gone.
- Changed in `Core`: `AcceptanceTests`, `Constants`, `DiagnosticLog`, `Events`, `FCOItemSaver`, `Init`, `RuleTests`, `ScanPerformance`, `Settings`, `Tests`, `Utils`.
- Changed in `Tracking`: `AutoCategoryIntegration`, `CurrencyPanel`, `EditPanelAutoCategoryTab`, `EditPanelCurrenciesTab`, `EditPanelGroupsTab`, `EditPanelItemsTab`, `ItemDatabase`, `ItemFilters`, `ItemTrackerPanel`, `PanelLayout`.
- Changed elsewhere: `Banking/BankTransfers.lua`, `Banking/CurrencyHelper.lua`, `Bindings.xml`.
