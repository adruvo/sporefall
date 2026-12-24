# Architecture

Godot 4.7.2 (standard build), GDScript only, statically typed everywhere. The rules below
are about keeping game rules testable and keeping store and platform code out of the game.

## Layers

```
src/sim/        Pure rules. RefCounted only. No Node, no singletons, no engine time.
src/data/       Plain data and file formats: GameConfig, save store + migrations, settings data.
src/core/       Engine helpers without game rules: object pool, juice, screen shake, hit-stop,
                input glyphs, procedural sounds, dev tool hook.
src/platform/   PlatformBackend interface, NullBackend (local), SteamBackend (GodotSteam adapter).
src/store/      Entitlements and the IapBackend interface (NullIap, PlatformInventoryIap, PlayBillingIap).
src/autoload/   Thin singletons that connect the layers to the engine.
src/ui/         Theme, screens and widgets.
src/game/       The game view. Reads input, steps the sim, draws, adds juice.
```

Allowed direction of dependencies: `game` and `ui` may use everything. `autoload` may use
`core`, `data`, `platform`, `store`. `sim` may use only `sim` (and plain data classes).
Nothing outside `src/platform/steam_backend.gd` may mention Steam.

## The sim rule

Everything that decides the outcome of the game lives in `src/sim/` as `RefCounted` classes:

- no `Node`, no autoload access, no `Input`, no `Time`, no global `randi()`;
- randomness only through `SimRng` (seeded, state can be saved and restored);
- time only through `step()` calls. The view turns frame time into steps with `FixedTick`.

This makes a run reproducible from its seed (daily runs, replays, bug reports) and lets unit
tests run thousands of ticks in milliseconds.

## The dish sim

```
DishSim            one run: phases, tips, mat spread, nutrients, payout
  DishGrid         192 x 192 cells in packed arrays plus the two RGBA8 buffers the shader reads
  VeinTree         which cells carry the colony: cheapest paths from the first spore, sliced per tick
  Pruner           what a cut is worth, the surge after it, where a shoot breaks out
  ChainReaction    finds food for tips that smell, queues the jumps of the chain mutation
  DishThreats      rival colonies (growth, bite, tough core), antibiotics
  MatSpread        the mat behind the tips: a frontier queue with a budget per tick
  Drive            how awake the mat is: a large one creeps until the player pulls, cuts or bursts
  LastStand        the climax: a dish at its goal fights back until it was held long enough
    StandAssault   what it fights with: blows that are announced, land or are answered, and the
                   fury that quick answers wake. One per
                   dish: StandQueen, StandFlashes, StandGlaciers, StandSchool, StandPlague,
                   StandRestart. The view, the hints and the bot ask it where the answer is
    BarrenGround   burnt gel that some of them leave and that opens again by itself
  FoodStores       the honey of a hoarder, opened by a burst
  SporeLanding     what a spore does where it comes down
  BurstTempo       the rhythm of the bursts: what a cloud gains by tapping on, a mortar by hitting
  DishHazards      everything a dish does to the colony in one place, stepped once per tick
    UvChamber      dish 2: lamps, plate shadows, sun blooms, flash marks
    FrostField     dish 3: heat coils in turns, ice that grows, melts and shatters
    StreamField    dish 4: the current, drifting food, swimmers that graze
    VirusFront     dish 5: needle, spread through connected growth, scabs, immunity
    PowerLines     dish 6: sockets at the rim that switch the machines off for good
    LabShifts      dish 6: which machine has the power, the breaks and the announcements
    StrainDrops    late tiers: marks a spot and drops a resistant strain, DishThreats grows it
  SporeCloud       spores in flight after a burst
  SimEvents        what happened this tick, for sound and effects; the view clears it
  CellQueue        ring queue of frontier cells without duplicates
Overgrowth         after the run: the colony grows over the rest of the dish for the takeover
DishSpec / DishLayout / DishContent   what a dish holds at a tier and where it is placed
RunParams          every number and rule switch of a run; MutationRules.params builds it
MutationRules      costs, reachability in the web, effect texts
RunResult          what a finished run pays and which records it can beat
Feats              three challenges per dish, counted from the sim, paid once by SaveProfile
DishGoals          the marks on the rim, what is next and what reaching one pays
BotReflexes        how the bot answers a swimmer, a needle and the cold
LateRun            one bot run with everything grown, for the fork and idle tests
BotPlayer / CampaignBot   a scripted player in several styles and hands for balance, hints and the menu dish
```

Growth has two parts. Hyphal tips are agents that walk, branch, tire and eat; they give the
colony its shape and are what the player steers and cuts. Behind them a frontier queue
fills in a mat at a rate that grows with the size of the colony, which is what makes a late
run cover the dish. Data lives in `src/data/`: `DishDefs` (dishes and tiers) and
`MutationDefs` (the web).

Channels of the two textures, the only data the shader gets per cell:

| | R | G | B | A |
| --- | --- | --- | --- | --- |
| `tex_a` | mycelium | rival | antibiotic, ice | scar of an eaten nutrient, scab of a cut |
| `tex_b` | way to the first spore | birth time | symbiont, or sick in a dish with a virus | vein strength |

`tex_b` is zero without mycelium, so a blurred channel divided by the blurred mycelium has
no seam at the edge. Both textures are full: a new value needs a channel that can be shared. Ice and
antibiotic never appear in one dish; the shader knows which one from the dish.

The view (`src/game/`) is `Game` (input, loop, flow), `DishView` (uploads the two buffers
and runs `dish.gdshader`), `ThreatPools` (where the mat gives up its light around a danger), `ChamberLayer` (lamps, plates, blooms, flash
marks of dish 2), `HazardLayer` (coil clock, inlet, swimmers, needle, sockets), `StrainLayer`
(pipette and crown of a strain), `StandLayer` (the queen, flashes, glaciers, schools, needles and
sockets of the last stand), `RimLayer` (coverage, last stand
and shifts on the rim), `DishOverlay` (nodes, tips, spores, sparks, numbers, pointer),
`RunFx` (turns `SimEvents` into sound, light and particles; the picture itself stands still,
see `ScreenShake`), `RunCoach` (hints and their
markers in the dish), `GameHud` with `HintLine` (one line of advice, never over the dish or its ring), `GoalPlate`, `FeatList` and `ControlsLegend`, `RunSummary` with `GoalBar`,
`TakeoverStage` (fruiting bodies by `FruitBrush`, spores and the stamp over an eaten dish), `Overrun` (the
colony leaves the last dish), `MutationWeb` and `EndScreen`. The web is a `WebStage` (lens,
hyphae, fork marks) with `MutationNode` buttons, one `PageTab` per dish and the drawings of
`MutationIcons`. `MutationMovie` shows a node at work; its scenes are `MovieGrowth` and
`MovieHazards`, drawn with `MovieBrush`. A new mutation needs a scene there too. `GestureReader` in `src/core/` turns one pointer into the
three verbs: hold = pull, fast swipe = cut, short tap = burst.

Small round and straight shapes go through `SoftBrush`: discs and lines cut from one texture, which
the engine puts into one drawing. `draw_circle` and `draw_line` with smooth edges are a drawing
each, and with hundreds of them the readouts and layers cost more than the dish. `Grain` holds
the noise patterns of all shaders, painted once behind the boot screen.

A finished mat steps back. The more of the dish is covered, the calmer the shader draws growth
that is no longer young: less light, less vein, less grain. Light belongs to the open front, to
the heart of the colony and to what threatens. `ThreatPools` hands the shader up to twelve spots
with strains, marks and blows; around them the mat goes dark, so the danger lies in a hole and
not on a carpet. Judge a change there with the picture shrunk to a third.

Rules of the view: a ring in the dish means danger, good news is a glow
(`DishOverlay.add_glow`), and what is new in a dish stands in the left panel
(`GameHud.set_news`), never in a toast over the dish. In the lab a machine gets its power only
through `set_power`, called by `DishHazards` when `LabShifts` changes.

## Autoloads

Order in `project.godot` matters (later ones use earlier ones).

| Name | File | Job |
| --- | --- | --- |
| `Events` | `src/autoload/events.gd` | Signal bus only. No state. |
| `Settings` | `src/autoload/settings.gd` | Loads `user://settings.cfg` into `SettingsData`, applies it at boot and on change. |
| `Platform` | `src/autoload/platform.gd` | Owns `backend`, `iap`, `entitlements`. Pumps SDK callbacks. |
| `Save` | `src/autoload/save.gd` | Holds the loaded save dictionary; files are handled by `SaveStore`. |
| `Audio` | `src/autoload/audio.gd` | Pooled SFX and UI players, two ambient beds, limiter, automatic button sounds. `GameSounds` and `SfxSynth` build the sounds on a worker thread at boot. |
| `InputHints` | `src/autoload/input_hints.gd` | Tracks the last used device for glyph hints. |
| `Mobile` | `src/autoload/mobile.gd` | Android back button, safe area changes, phone UI switch. See `docs/mobile.md`. |
| `SceneRouter` | `src/autoload/scene_router.gd` | Scene changes with a fade that lasts until the new scene has built itself (`Juice.reveal`), global toast, dev tools hook. |

None of them contain game rules. Each keeps its logic in a plain class that is unit tested
(`SettingsData`, `SaveStore`, `SaveMigrations`, `InputGlyphs`, `PlatformFactory`, ...).
`InputHints` was added to the list in the original brief because device tracking needs
`_input` and fits none of the others.

## Platform and store

```
game code
   |  Platform.entitlements.is_full_game() / owns_dlc(id) / owns(product)
   |  Platform.iap.purchase(product) / request_products()
   |  Platform.backend.unlock_achievement / set_stat_int / submit_score / fetch_top ...
   v
Entitlements ----> IapBackend ------------> NullIap                (editor, tests, no SDK)
     |                  \-----------------> PlatformInventoryIap   (Steam Inventory Service)
     v                                              |
PlatformBackend <-----------------------------------/
     |---- NullBackend    local JSON: achievements, stats, leaderboards, inventory
     \---- SteamBackend   GodotSteam through Object.call(), only if the extension is loaded
```

- `PlatformFactory.create()` uses `SteamBackend` only when `ClassDB.class_exists("Steam")`,
  the singleton exists and `steamInitEx` reports success. Otherwise `NullBackend`.
  GodotSteam binaries are not in this repository.
- `PlatformBackend` covers: achievements, stats (int and float), DLC ownership,
  leaderboards (`submit_score`, `fetch_top`, `fetch_around_player`) and the hosted item store
  (`list_store_items`, `start_purchase`, `owned_items`). Answers that need the network arrive
  as signals. Connect before calling: `NullBackend` emits before the call returns.
- Cloud saves are Steam Auto-Cloud: configured in Steamworks, no code.
- `ISteamMicroTxn` is deliberately not used. It needs an own web server.
- No paid random rewards. Every `StoreItem` / `StoreProduct` has fixed, listed content.
- Business models (`Entitlements.Model`):
  - `PREMIUM` (desktop): the purchase is the unlock. The demo is a separate export with the
    feature tag `demo` (`OS.has_feature("demo")`). DLC is asked from the platform.
  - `FREE_WITH_UNLOCK` (mobile): free download, one non-consumable product
    (`GameConfig.FULL_UNLOCK_PRODUCT`) unlocks the full game through the `IapBackend`.
- In `NullBackend` and `NullIap` purchases succeed only in debug builds
  (`simulate_purchases`), so a release build without a real store never hands out paid items.

Game code asks `owns(...)` and never calls a store SDK.

## Save

`SaveStore` (JSON):

- every file has an integer `version`; `SaveMigrations.migrate()` upgrades step by step
  (`_v1_to_v2`, `_v2_to_v3`, ...) and fills keys that are missing;
- atomic write: write `save.json.tmp`, parse it back, move the old file to `save.json.bak`,
  rename the temp file over `save.json`;
- recovery: broken main file is moved to `save.json.corrupt` and the backup is used; with
  no usable backup the game starts with defaults; a file from a newer build is kept as
  `save.json.newer` and never overwritten in place;
- `SaveStore.last_status` tells what happened, `Save` turns it into a toast.

To change the format: bump `CURRENT_VERSION`, add one migration step, add
`test/fixtures/saves/vN.json` and a test. Old steps are never edited.

## Settings

`SettingsData` holds the values; `Settings` applies them: master / music / SFX volume (the
UI bus follows SFX), window mode, vsync, UI scale (`content_scale_factor`), language,
reduced motion, screen shake amount, color-safe palette flag and input bindings. Bindings
are stored as `InputEvent` objects in the config file, only for actions the player changed.
`ui_*` actions are not rebindable so menus always work.

## UI

- Base size 1920x1080, stretch mode `canvas_items`, aspect `expand`. 1280x800 (Steam Deck),
  16:10 and ultrawide get more space instead of bars. Layout uses containers and margins,
  never fixed screen positions.
- The smallest font in the theme is 24 px, which is 16 px on a 1280x800 screen. A test
  enforces it.
- `ThemeBuilder` builds the theme in code from `Palette`; `tools/build_theme.cmd` saves it
  to `src/ui/theme/main_theme.tres`, the project default theme. Font: Outfit (OFL).
- Every screen works with keyboard, gamepad, mouse and touch: a first focus is set on
  open, focus states are visible, `UiOverlay` locks the screen below a modal and gives the
  focus back on close.
- `ui_accept` and `ui_cancel` are overridden in `project.godot` to add gamepad A and B.
  Godot's defaults have no gamepad button for them.
- Texts are translation keys from `locale/strings.csv` (en, sk). No literal UI text in code.
- A number with a word goes through `Counted.text(KEY, n)`: three keys, `_ONE`, `_FEW` (Slovak
  2 to 4) and `_MANY`.
- Motion goes through `Juice` presets and respects the reduced motion setting.

### The laboratory

`src/ui/lab/` holds what makes the screen a workbench. `Backdrop` stacks `bench.gdshader`
(one `style` per dish: oak, punched steel, frosted steel, tread plate, cloth, tiles),
`LabProps` (paper, hoses and growth that lie flat), `LabSolids` (the cases, bowls, rods and screws
of everything with a body), `LabMachines` (what moves in the two instruments of a dish and reads the
sim, 20 pictures a second), a second `LabSolids` for the glass in front of it and the spores in the
air. A body is a rounded box, disc or ring with `solid.gdshader`: material, bevel, light, worn edges
and its own shadow. Bench and bodies are painted into a
`SubViewport` and again only when the dish, the size or the glow of the colony has changed. Readouts are `InstrumentPanel` housings with `Dial`
and `Vial` in them. All of it is drawn in code. The mutation web is seen through an eyepiece
(`lens.gdshader`, one rect behind `WebStage`), and its nodes and the colony in the middle are glass
beads (`bead.gdshader`, round for a stat, six sided for a rule).

What costs time is drawing calls from script, not the graphics card, so things are drawn only
when they have moved: the face of a `Dial` once, its hand when the value changes, the layers on
the dish when the sim has ticked (`DishView.fresh`), sparks and rings 60 times a second.
Simple graphics keeps everything to the ticks of the run, stops the liquids and the air, slows
the instruments to 8 Hz and draws the dish with its own build of the shader (`ShaderVariant`,
`#ifdef SIMPLE`): a branch on a uniform cost its samples even when it was not taken.

### The start

`src/ui/boot/boot.tscn` is the main scene. It repeats the splash of the window at the same size
and lets a ring grow around it while the menu loads on another thread; the game goes on loading
behind the menu. `BootScreen` must stay small: whatever it names is loaded before the first
picture. The menu dish (`MenuCulture`) plays its first seconds on a worker. Dev tools skip the
boot screen, except `--frames`.

The window, the splash and the exe show our own icon, never the engine's logo
(`app_icon_test.gd`, `application/icon` in `export_presets.cfg`).

On a phone (`Mobile.is_phone()`) every page stands in a `PhonePage`, which enlarges it until
it fills the safe area.

## Dev tools

`DevTools` reads arguments after `--` and attaches a tool node from `tools/`:
`--autoplay=smoke` (scripted playtest with screenshots; more scenarios in `docs/testing.md`) `--bench=N` (performance bench),
`--gallery=NAME` (the same pictures at the same moments, for before and after) and `--frames=N`
(names every slow frame from the first picture into a run).
The `tools/`, `test/`, `docs/`, `ci/` folders and gdUnit4 are excluded from exports.
