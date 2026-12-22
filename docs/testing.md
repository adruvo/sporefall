# Testing

Four layers, from fast to slow. All of them are run by CI except the Windows screenshots.

| Layer | Command | What it proves |
| --- | --- | --- |
| Lint and type check | `tools\lint.cmd` | Format, style, every script compiles with unsafe code as errors |
| Unit and integration tests | `tools\run_tests.cmd --headless` | Rules, save, settings, platform, store, UI navigation |
| Coverage report | `tools\coverage_report.cmd` | Every non-view class is named in a test |
| Visual playtest | `tools\autoplay.cmd` | The real game is played with mouse, keys and gamepad from the menu to the ending and back; screenshots |

## Lint and type check

```
pip install "gdtoolkit==4.5.0"
tools\lint.cmd            check
tools\lint.cmd --fix      run gdformat in place first
```

Three steps: `gdformat --check src test tools`, `gdlint src test tools` (rules in
`.gdlintrc`, line length 100), then `tools/check_scripts.gd` loads every script in `src/`,
`test/` and `tools/` and fails if one does not compile.

The type check is strict because `project.godot` turns these GDScript warnings into errors
(addons are excluded through `directory_rules`): `untyped_declaration`,
`unsafe_property_access`, `unsafe_method_access`, `unsafe_cast`, `unsafe_call_argument`.
In practice: declare every type, and narrow a `Variant` before using it:

```gdscript
var raw: Variant = data.get("score", 0)
if raw is int:
	var score: int = raw
```

gdtoolkit 4.5.0 parses all syntax used in the project on Godot 4.7.2, including typed
dictionaries. If a newer syntax ever breaks `gdformat`, do not use that syntax.

## Tests (gdUnit4 6.2.3)

```
tools\run_tests.cmd --headless                              all tests, no window (CI mode)
tools\run_tests.cmd                                         all tests in a real window
tools\run_tests.cmd --headless res://test/unit              one folder
tools\run_tests.cmd --headless res://test/unit/sim_rng_test.gd
```

Exit code 0 means all passed, 100 means failures. HTML and XML reports go to `reports/`.

What the script runs, verified on Windows with Godot 4.7.2:

```
godot --headless --path . --import
godot --headless --path . -s -d --remote-debug tcp://127.0.0.1:0 ^
    res://addons/gdUnit4/bin/GdUnitCmdTool.gd -a res://test -c --ignoreHeadlessMode
```

Facts found while setting this up:

- The stock `addons\gdUnit4\runtest.cmd -a res://test -c` (with `GODOT_BIN` set) works and
  opens a window. It cannot run headless because it passes its arguments to the test tool,
  not to the engine.
- Headless without `--ignoreHeadlessMode` aborts with exit code 103 ("Headless mode is not
  supported"). With the flag, all tests here pass headless, including the scene runner
  tests: they send key and gamepad events through `Input.parse_input_event`, which works
  without a display. Tests that need real mouse positions or rendering would not; put such
  checks in the autoplay run instead.
- `--remote-debug tcp://127.0.0.1:0` only stops Godot from opening its interactive
  debugger on a script error. The two "remote port" error lines it prints are expected.
- The import step must run first so new `class_name` scripts and the translations exist.
- A failing test that leaves the tree paused can keep a windowed run from exiting. The
  suites unpause in `after_test`; keep that when adding pause related tests.

### Layout

```
test/unit/           one suite per class or small group of classes
test/integration/    scene runner suites: menu navigation, game flow
test/fixtures/       saves/v1.json ... one file per save version, broken files, FakeSteam
```

### Rules for tests

- Tests are statically typed like the rest of the code.
- Never touch the real user files: suites that use `Settings` or `Save` call
  `Settings.use_path(...)` / `Save.use_path(...)` with a path from `create_temp_dir`.
- Scene runner suites set `Settings.set_reduced_motion(true)` so tweens do not add timing.
- A scene under test must not change scenes (`SceneRouter.go_to` would replace the test
  runner). Scene changes are covered by the autoplay run.
- Game scenes pause when the window loses focus. Suites that load them set
  `DevTools.force_automated = true`.
- Save format: every version has a fixture and a test that loads it
  (`test_every_version_has_a_fixture` fails when one is missing).
- Platform code is tested against `NullBackend` and, for the Steam adapter, against
  `test/fixtures/fake_steam.gd`, which mirrors the GodotSteam method and signal names.

## Balance test

`test/unit/bot_and_balance_test.gd` plays whole campaigns headless with `CampaignBot`
(a `BotPlayer` that drops, pulls toward food and bursts, and buys the cheapest mutations
after every run) over 8 seeds and asserts: the first run pays enough for a first purchase,
dish 1 is consumed after 8 to 14 runs (8 to 11 measured), active play (prune, pull, burst)
needs less than 80 percent of the runs of passive play and less than 90 percent of the same
play without pruning (10.4, more than 20 and 15.2
measured over 5 seeds; passive play is stopped at 20 runs), careful cuts beat blind
slashing, a novice reaches the first mark in run 2 to 5, income grows at least threefold
over the campaign, dish 2 holds a fresh colony back and takes at least three runs (7
measured), the same seed gives the same campaign, and one campaign goes through all six
dishes to the ending with 4 to 20 runs in each and 42 to 75 in all (10, 7, 10, 8, 6, 4
measured). `tools/balance_probe.gd` prints the
first mark, the runs per dish and the mean coverage of the first runs for five play styles
(passive, novice, careless, no prune, active). With `--nodes` it prints what the top level of
every mutation changes in a single run, for a colony after two runs and one after five. A
mutation that moves neither coverage nor biomass is a dead choice. Use 64 seeds to decide:

```
godot --headless --path . -s res://tools/balance_probe.gd -- --seeds=64 --dish1
godot --headless --path . -s res://tools/balance_probe.gd -- --seeds=64 --nodes
godot --headless --path . -s res://tools/balance_probe.gd -- --styles=NOVICE --runs
```

A bot is not a player. It picks the best of a few random cuts and steers without thinking
ahead, so a person
who plays well is faster than these numbers and a person who only watches is slower.

### Late runs

`test/unit/late_run_test.gd` plays colonies with every mutation on the hardest tier of every
dish (`LateRun`). It asserts, dish by dish, that a player who only drops the first spore and
watches never takes the dish, that an active one always does, with time to spare and not in
under ten seconds, and that the active run also banks more biomass. The second test turns
every fork both ways and asserts that each side is the better one in at least one dish. To see
the numbers:

```
godot --headless --path . -s res://tools/late_probe.gd -- --seeds=12           every style
godot --headless --path . -s res://tools/late_probe.gd -- --forks --seeds=16   both sides of every fork
```

Measured on 2026-12-22, five seeds, hardest tier, everything grown. The dish fell for the
idle player in 0 percent of the runs and for the active one in all of them:

| Dish | Idle: clock runs out at | Idle: covered | Active: dish falls after | Biomass idle / active |
| --- | --- | --- | --- | --- |
| 1 | 45 s | 92% | 16.3 s | 4228 / 5176 |
| 2 | 45 s | 65% | 13.9 s | 9880 / 13369 |
| 3 | 45 s | 89% | 17.6 s | 5685 / 6900 |
| 4 | 45 s | 86% | 15.6 s | 6189 / 7595 |
| 5 | 45 s | 75% | 15.0 s | 6533 / 7543 |
| 6 | 69 s | 93% | 20.8 s | 8453 / 9915 |

In 0.5.0 every style took every one of these dishes in 11 to 23 seconds, watching included.

Test runs set `NO_STEAM=1` and never use a real Steam account. The real client is checked
by hand with `tools\steam_check.cmd` (see `docs/steam-integration.md`).

## Coverage report

GDScript has no working line coverage tool, so the project uses a simple rule:

```
tools\coverage_report.cmd
```

lists every script in `src/` and whether any test file names its class (or autoload). The
command fails when a class outside the view folders (`src/game`, `src/ui/main_menu`,
`settings`, `pause`, `dialogs`, `widgets`) is not named. It must stay at 100 percent. It is
a floor, not a proof: it shows that a test exists, not that the test is good.

## Visual playtest

```
tools\autoplay.cmd                 1920x1080, screenshots in out\autoplay
tools\autoplay.cmd 1280x800        Steam Deck size
tools\autoplay.cmd 1920x1080 late  only a late run of dish 1 and its takeover
tools\autoplay.cmd 1920x1080 uv    only a late run of dish 2
tools\autoplay.cmd 1920x1080 dish4 a late run of any dish from 3 to 6
tools\autoplay.cmd 1920x1080 final the last dish, the epilogue and the credits
tools\autoplay.cmd 1920x1080 motion  frame sequences of drop, pull, cut and burst
tools\autoplay.cmd 1920x1080 campaign  the whole game to the ending, six times as fast
tools\autoplay.cmd 1920x1080 first the first five runs of a new player, every hint
tools\autoplay.cmd 1280x800 first_sk  the same in Slovak
tools\screenshots.cmd              1920x1080, 1280x800, 2560x1080 into out\screens\<size>
```

`tools/autoplay.gd` is attached when the game starts with `-- --autoplay=smoke`. It sends
real mouse, key and gamepad events and plays the whole loop: menu, settings, a first run
that ends on the clock, the summary, purchases in the mutation web, a second run with a
pause, a late run that consumes the dish, the takeover, the ending, dish 2, back to the
menu, a reload of the save from disk, the Slovak menu and the quit dialog. It checks the
expected screen after each step and saves a PNG
with `get_viewport().get_texture().get_image()` after `RenderingServer.frame_post_draw`.
Frames over 50 ms during a late run are printed with their tick. It needs a real window (not `--headless`). It uses its own settings and save files. Exit
code 0 and the line `AUTOPLAY OK` mean every step saw the screen it expected.

`campaign` plays from an empty save to the epilogue with real input at six times the speed
(about ten minutes) and prints a line per run. Last result, 0.6.0, 2026-12-22: 70 runs (15, 5, 14,
17, 11, 8 per dish), 49.1 minutes inside runs, every ending seen.

The screenshots are for looking at. After any visible change open them and check: nothing
clipped or overlapping at 1280x800, focus ring visible, text readable, hints match the
device. `out/` is ignored by git and by Godot (`out/.gdignore`).

### The same picture before and after

```
tools\gallery.cmd NAME [WxH] [--only=screens|strip] [--phone] [--demo]
```

`tools/gallery.gd` takes every screen and every dish at fixed moments of a seeded run and
writes them to `out\gallery\NAME` (or `GALLERY_DIR`). A name that ends with `_sk` is in Slovak.
Run it before and after a visual change and put the pairs side by side.

### Start and hitches

```
godot --path . -- --frames=20
```

`tools/frame_log.gd` starts the game as a player does, opens the first dish, lets the bot play
and prints when the first picture and the menu came and the longest frame of every stage. In
0.5.0 the window stood still for 2.0 to 2.4 seconds and opening a dish had frames of 573 and
192 ms. The causes were the scripts and shaders of the menu and the game, compiled on the main
thread, and 240 ticks of the menu dish played in one frame. Now they load behind the boot
screen: first picture after about 1.4 s (most of it is the engine), menu after 2.4 s, nothing
over 30 ms while playing. Two longer frames remain, 54 to 87 ms at the cut to the menu and
57 to 74 ms behind the black fade into a dish.

To cover a new screen add steps to `_smoke()` or a new scenario function.

## Performance bench

```
tools\bench.cmd 3000
tools\bench.cmd 3000uv      dish 2 with two lamps
tools\bench.cmd 3000d5      any dish, d1 to d6
tools\bench.cmd 3000d5low   with simple graphics
```

`tools/bench.gd` plays a fully mutated colony on the hardest tier of a dish with the bot,
steps the sim at its real rate, draws it with the bench and the readouts around it and prints
average, median, p95, p99 and worst frame time, the time on the graphics card, the cost of one
sim step and `Performance` monitors. Vsync is off for the run. `--without=hud,layers` (also
`bench`, `surface`, `overlay`, `bot`) leaves parts out, to see what they cost.

Measured on the development PC (RTX 3070 Ti, Ryzen 7 3700X) at 1920x1080, 900 frames,
2026-12-22, one after another while several other games ran on the same PC. Mean (p95) in ms:

| Dish | 0.5.0 | 0.6.0 | Simple graphics | GPU 0.6.0 / simple |
| --- | --- | --- | --- | --- |
| 1 | 3.9 (6.6) | 3.1 (5.5) | 2.9 (4.9) | 0.35 / 0.26 |
| 2 | 6.9 (10.4) | 4.7 (8.3) | 4.4 (8.1) | 0.40 / 0.30 |
| 3 | 4.5 (8.0) | 3.6 (6.5) | 3.2 (5.9) | 0.39 / 0.28 |
| 4 | 4.3 (6.6) | 3.4 (6.2) | 3.1 (5.4) | 0.37 / 0.28 |
| 5 | 4.8 (7.8) | 3.6 (6.8) | 4.3 (7.8) | 0.36 / 0.29 |
| 6 | 8.0 (13.2) | 5.2 (8.8) | 4.7 (8.9) | 0.40 / 0.31 |

Dish 6 is over the limit in this table. On a calmer PC the same day it took 3.6 ms (p95 6.5)
and 0.5.0 took 4.9 (8.0). In dish 5 simple graphics measured slower here, on the calmer PC the
two were equal: other programs move these numbers by more than the setting does.

The limit is 5 ms on average. The time goes into draw calls from script and into the sim, not
into the graphics card, so simple graphics saves mostly processor time: fewer redraws of the
layers, instruments and liquids, and a shorter build of the dish shader. It was not measured on
a weak graphics chip. Run the bench again after any change to `DishSim`, `DishView` or the
shader and update the numbers here.

## CI

`.github/workflows/ci.yml` on every push to `main` and every pull request (Ubuntu,
`chickensoft-games/setup-godot@v2`, Godot 4.7.2 without .NET, export templates included):

1. `gdformat --check`, `gdlint`
2. import, type check, all tests headless, coverage report
3. export Windows and Linux (full and demo), start the Linux build headless for 120 frames
4. upload test reports and builds as artifacts

A second job runs the autoplay smoke under `xvfb` at 1280x800 and uploads the screenshots.
It uses software rendering and is marked `continue-on-error`: it informs, it does not block.
