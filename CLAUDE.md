# Conventions for agents working in this repository

Sporefall: a short incremental game where mycelium eats a petri dish. Design in
`docs/gdd.md`, state and next steps in `docs/plan.md`.

Godot 4.7.2 standard build (not .NET). GDScript only. Read `docs/architecture.md` first.

## Hard rules

- Static typing everywhere. `untyped_declaration`, `unsafe_property_access`,
  `unsafe_method_access`, `unsafe_cast` and `unsafe_call_argument` are errors in
  `project.godot`. Do not lower them; fix the code (typed locals, `is` checks before use).
- Game rules live only in `src/sim/` as `RefCounted` classes: no `Node`, no autoloads, no
  `Input`, no `Time`, no global `randi()` / `randf()`. Randomness through `SimRng`, time
  through `step()`.
- Autoloads never contain game rules. Put logic in a plain class and test it.
- No store or platform SDK calls outside `src/platform/` and `src/store/`. Game code asks
  `Platform.entitlements` / `Platform.iap` / `Platform.backend`.
- No paid random rewards. No `ISteamMicroTxn` (needs an own server).
- UI text is a translation key from `locale/strings.csv` with both `en` and `sk` filled.
- Every screen must work with keyboard, gamepad, mouse and touch: set a first focus, keep
  focus states visible, open modals with `UiOverlay.open` and close with `UiOverlay.close`.
- Never use the em dash or en dash characters anywhere. Plain hyphen only.
- Commits: short imperative subject, no AI attribution, no Co-Authored-By lines.
- Never chain tests and `git push` in one command. Run, read the result, then push.
- Documents go in `docs/`. Update them in the same change as the code.
- No secrets, keys, personal e-mail addresses or local user paths in the repository.
  Only assets whose license allows redistribution, with the license file next to them.

## Commands (Windows, from the repository root)

```
tools\lint.cmd                       gdformat --check, gdlint, compile all scripts
tools\lint.cmd --fix                 reformat first
tools\run_tests.cmd --headless       all tests, exit 0 = green (this is what CI runs)
tools\run_tests.cmd --headless res://test/unit/save_store_test.gd
tools\coverage_report.cmd            every non-view class must be named in a test
tools\autoplay.cmd [WxH]             scripted playtest, screenshots in out\autoplay
tools\screenshots.cmd                the same at 1920x1080, 1280x800 and 2560x1080
tools\autoplay.cmd WxH late|dish3|final   one late run; "campaign" plays the whole game
tools\bench.cmd [frames]             frame time of a full, busy dish (3000d5 = dish 5, 3000d5low)
tools\build_theme.cmd                regenerate src\ui\theme\main_theme.tres
tools\export.cmd [demo]              release builds in build\
tools\android.cmd debug|run|log       Android debug APK, install and start, see docs\mobile.md
tools\build_icon.cmd                 redraw assets\icon from tools\icon_art.gd
tools\fetch_godotsteam.cmd           download the GodotSteam binaries (once per clone)
tools\steam_check.cmd                check the Steam adapter against the running Steam client
```

`GODOT_BIN` overrides the Godot executable. Lint needs `pip install "gdtoolkit==4.5.0"`.

## Workflow

1. Make the change with tests. New class outside the view folders: add a unit test that
   names it, or `tools\coverage_report.cmd` fails.
2. `tools\lint.cmd`, then `tools\run_tests.cmd --headless`.
3. Anything visible changed: run `tools\autoplay.cmd` and look at the PNG files yourself.
   The UI must look deliberate at 1920x1080 and at 1280x800.
4. After adding a script with `class_name`, the class cache must be refreshed
   (`godot --headless --path . --import`); the tool scripts do it for you.

## Gotchas

- Godot's default `ui_accept` / `ui_cancel` have no gamepad button. They are overridden in
  `project.godot`; keep the override.
- `Control.set_anchors_preset` on a node that is not laid out yet gives a zero sized
  control. Use `set_anchors_and_offsets_preset`.
- Do not tween the position of a container child: the container sets it. Slide a node
  that is placed by anchors (see `Juice.slide_in`).
- A `SceneTree` script run with `-s` cannot use autoload names in `_init`. Tools that need
  autoloads work in `_process`.
- Folders `out/`, `build/` and `reports/` hold a `.gdignore` so Godot does not import
  screenshots and builds. Keep those files.
- gdUnit4 `scene_runner` scenes must not call `SceneRouter.go_to`: it would replace the
  test runner's scene. Scene changes are covered by the autoplay smoke run.
- Typed parameters reject freed objects at the call site. Hold possibly freed nodes in a
  `Variant` and check `is_instance_valid` first (see `ObjectPool.acquire`).
- gdtoolkit 4.5.0 parses everything used here, including typed dictionaries. If a newer
  syntax breaks `gdformat`, avoid the syntax.

## Mobile

- Read `docs/mobile.md` first. Never make or commit a release key.
- New full screen UI: `SafeArea.keep(content)`, not the background. Phone-only choices ask
  `Mobile.is_phone()`. Nothing is opened directly inside an application notification.
- `AudioStreamWAV.loop_end` is the last frame, not the length: `total` crashes on Android.
- After a change to `src/store/play_billing_iap.gd` keep `FakePlayBilling` equal to the plugin.

## Steam

- Read `docs/steam-integration.md` before touching `src/platform/steam_*.gd`.
- The binaries in `addons/godotsteam/win64` and `linux64` are fetched, never committed.
- Tools run with `NO_STEAM=1`. Only `tools\steam_check.cmd` uses the real Steam client; run
  it after every change to `SteamBackend` or `SteamLobby` and keep `FakeSteam` equal to the
  real signatures. It must not print or store the Steam id or the player's name.
- Steam answers arrive in `tick()`. `FakeSteam` does the same; tests pump with `tick()`.
- While `GameConfig.STEAM_APP_ID` is 480 (Spacewar) the game writes no stats, achievements
  or scores: every such call goes through `GameConfig.platform_writes_allowed()`.

## Game specific rules

- `src/sim/dish_sim.gd` is at the 600 line lint limit. New rules go into their own class
  (as `DishThreats` and `SporeCloud` did), not into that file.
- The view never changes sim state except through `drop_spore`, `set_steer`, `prune`,
  `burst` and `finish_now`. Feedback is driven by `SimEvents`, read once per frame in `RunFx`.
- Every balance change: run `tools/balance_probe.gd` headless and keep
  `test/unit/bot_and_balance_test.gd` green (dish 1 falls in 8 to 14
  bot runs, active play clearly beats passive play).
- A new mutation: one line in `MutationDefs`, its effect in `MutationRules.params`, two keys
  in the CSV (`MUT_<ID>_NAME`, `MUT_<ID>_DESC`), its drawing in `MutationIcons`. The tests check the keys and the layout.
- Mouse and touch reach the game through `Game._gui_input`; keys and gamepad through
  `_unhandled_input`. Keep every full screen child of the game on `MOUSE_FILTER_IGNORE`.
- The dish shader reads two RGBA8 textures written by `DishGrid`. All eight channels are in
  use (table in `docs/architecture.md`): share a channel before you think of a third texture.
- Every dish has its rule in one class (`UvChamber`, `FrostField`, `StreamField`,
  `VirusFront`, `PowerLines`), all owned and stepped by `DishHazards`. Pruning is in
  `Pruner`, the vein tree in `VeinTree`, the mat in `MatSpread`.
- A fork is two nodes that name each other in `other_side`. The save holds only the active
  side, turning it is free (`SaveProfile.turn_fork`). Never grant both sides in a tool.
- A new dish needs: `DishDefs`, a page of mutations, colors in `Palette`, props in
  `LabProps`, `DISH_NAME`, `NEWS_n_0..4`, `END_TITLE_n`, `END_TEXT_n` and `WEB_PAGE_n`.
- New sound: a layer recipe and a peak level in `GameSounds`; a sound that comes often goes
  into `FREQUENT` and gets several takes. The tests measure all of them.

## Changing shared pieces

- Save format: bump `SaveMigrations.CURRENT_VERSION`, add one step, one fixture, one test.
  Never edit an old step.
- Theme: edit `Palette` / `ThemeBuilder`, run `tools\build_theme.cmd`, commit the `.tres`.
- New setting: field in `SettingsData` (default, read, write, reset), setter and apply in
  `Settings`, a row in `settings_screen.gd`, keys in the CSV, tests for all three.
- New platform feature: add it to `PlatformBackend` with a local `NullBackend` version and
  tests first, then to `SteamBackend` and `FakeSteam`, then document it in `docs/release.md`.
