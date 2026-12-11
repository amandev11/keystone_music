# Player Controls Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Resize both vinyl players and provide persistent background choices for every player, including Custom style.

**Architecture:** Extend Settings and Appearance controls. Reuse vinylSize and the shared player selector; update VinylDeck and FullPlayer rendering.

**Tech Stack:** Flutter, Dart, SharedPreferences, flutter_test.

**Spec:** docs/superpowers/specs/2026-12-01-player-controls-design.md

## Follow-up implementation plan (2026-12-02)

- [ ] **Sheet gesture:** Create `test/player_sheet_gesture_test.dart`. Move one pointer slowly through the 25% crossfade with frames between events. Release on both sides of halfway and assert the final sheet geometry; repeat downwards and with cancellation. Run red, then retain gesture ownership in `lib/ui/player/player_sheet.dart` and settle cancellations with `release(0)`. Retest mini controls and scrolling.
- [ ] **Glass header:** In `test/player_rendering_test.dart`, change artwork tint twice, then clear it without remounting Listen Now. In `lib/ui/shell.dart` and `lib/ui/widgets/apple.dart`, feed `AppController.I.tint` only to that header and blend with the theme surface. Check missing art and unrelated pages.
- [ ] **Preferences and controls:** Extend `test/player_settings_test.dart` and `test/player_appearance_test.dart` for persistence, switching styles, size independence and migration. In `lib/core/settings.dart` and `lib/ui/screens/appearance_screen.dart`, seed Big vinyl size once from the legacy value. Expose ±25% X/Y offsets, flip and 60%–160% size for Big vinyl; expose bases and 80%–115% size for regular Vinyl.
- [ ] **Deck:** Extend `test/player_rendering_test.dart` for extremal sizes, flip plus offsets, default Original and base removal. Update `lib/ui/player/vinyl_deck.dart` to move the arm with the record, leave lettering unreflected, and render the seven bases behind the assembly.
- [ ] **Verify:** Run focused tests, `flutter test` and `flutter analyze`. Exercise slow drag and visual finishes on an available target. Fix reproducible regressions and report any unavailable device checks.

**Review focus:** interrupted drags, interactive mini controls, missing art, migrated preferences and flipped arm alignment on small screens.

## Global Constraints
- Slider range 0.8–1.15; default 1.0.
- Background labels Cover colours and Black; default Cover colours.
- Black disables background particles.
- No new dependencies, unrelated changes, commits or pushes.

## Review Focus
- Preserve existing saved vinyl size.
- Keep controls usable at Big vinyl size endpoints.
- Handle missing artwork with readable fallback.
- Expose every PlayerStyle under Custom.
- Apply background changes without requiring a song change.

### Task 1: Preferences and controls
**Files:** lib/core/settings.dart; lib/ui/screens/appearance_screen.dart; new test/player_settings_test.dart and test/player_appearance_test.dart.
**Interfaces:** Existing Settings.vinylSize; new String Settings.playerBackground, values coverColours and black.
- [ ] Write tests for background default coverColours, black persistence after reload, listener notification and existing vinylSize preservation.
- [ ] Write widget tests for slider visibility on vinyl and bigVinyl only, background options for all players, and selection of every PlayerStyle under Custom.
- [ ] Run flutter test test/player_settings_test.dart test/player_appearance_test.dart; confirm new requirements fail.
- [ ] Add persisted background setting using existing patterns; add background selector; broaden effective-style slider condition. Reuse existing shared Custom player selector.
- [ ] Rerun focused tests; require PASS.

### Task 2: Rendering
**Files:** lib/ui/player/vinyl_deck.dart; lib/ui/player/full_player.dart; new test/player_rendering_test.dart.
**Interfaces:** Consume Settings.playerBackground and Settings.vinylSize.
- [ ] Write Big vinyl geometry tests asserting diameter = available square width * 1.64 * vinylSize at 0.8, 1.0 and 1.15; preserve regular Vinyl formula.
- [ ] Write tests for black backdrop without particles across PlayerStyle values, artwork-derived coverColours including Retro CD, settings changes without song changes, missing artwork and endpoint layouts without overflow exceptions.
- [ ] Run flutter test test/player_rendering_test.dart; confirm failures before implementation.
- [ ] Scale Big vinyl record radius by vinylSize. Render black ahead of style-specific backdrop branches and suppress particles in black mode. Replace Retro CD teal with an existing artwork-derived backdrop. Confirm existing settings notifications rebuild the player.
- [ ] Run flutter test and flutter analyze; report existing findings separately from new failures.
- [ ] Obtain independent code review and resolve verified defects. Perform available app visual checks or explicitly report unavailable verification.
