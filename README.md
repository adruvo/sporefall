# Sporefall

A short incremental game with an ending. Glowing mycelium eats a petri dish while you steer
it and cut it. Each run lasts about 40 seconds; biomass buys mutations in a web that change
how the colony grows; a dish is finished when 90 percent of it is covered.

Godot 4.7.2 (standard build), GDScript only, statically typed. This repository holds the
complete game: six dishes, from the agar plate to the way out of the lab.

## How it plays

- Click (or tap) the dish to drop your spore.
- Hold to pull the hyphae toward the pointer. Pulling costs energy.
- Swipe fast across branches to prune them. Old growth and veins hold sap: it starts a surge.
- Tap a thick patch to burst it into spores that seed new colonies.
- Amber nutrient nodes pay biomass, more along a chain. Magenta rival colonies bite back
  until you grow into their core. Pale antibiotic discs block growth.
- A strong colony has to be led: far mats doze until you pull them awake, a resistant strain
  has to be caught with a burst before it lands, and every second to spare pays.
- Between runs, spend biomass in the mutation web. 64 nodes on six pages, five forks where one side excludes the other; some of them
  change a rule instead of a number.
- Keyboard and gamepad: move the cursor with WASD or the left stick, Space / A to drop,
  pull and burst, Shift / X to prune, Escape / Start to pause.

The demo build ends when dish 1 is consumed and shows a wishlist screen. The full build
moves on to the UV chamber.

## Requirements

- Godot 4.7.2 standard build. The scripts look in
  `%LOCALAPPDATA%\Programs\Godot\Godot_v4.7.2-stable_win64\`; set `GODOT_BIN` to the console
  executable if it is elsewhere.
- Python 3.9+ and `pip install "gdtoolkit==4.5.0"` for lint.
- Godot 4.7.2 export templates for Windows and Linux to export.
- `tools\fetch_godotsteam.cmd` once per clone for Steam builds: the GodotSteam binaries
  are not in git (`docs/steam-integration.md`). Without them the game runs on the local
  backend.

## Commands

```
tools\lint.cmd                    format check, lint, type check
tools\run_tests.cmd --headless    all tests (exit code 0 = green)
tools\coverage_report.cmd         every non-view class has a test
tools\autoplay.cmd                scripted playtest, screenshots in out\autoplay
tools\autoplay.cmd 1280x800       the same at Steam Deck size
tools\bench.cmd 3000              frame time of a full, busy dish
tools\gallery.cmd NAME [WxH]      every screen and dish at fixed moments, for before and after
tools\android.cmd debug           Android debug APK, then: tools\android.cmd run
tools\export.cmd                  Windows + Linux builds in build\
tools\export.cmd demo             demo builds (feature tag "demo")
```

Run the game: open the project in Godot and press F5, or `godot --path .` from the
repository root.

## Documentation

- [docs/gdd.md](docs/gdd.md): the game design, numbers and what the slice contains
- [docs/plan.md](docs/plan.md): what is done, what is weak, what comes next
- [docs/architecture.md](docs/architecture.md): layers, rules, how the pieces connect
- [docs/testing.md](docs/testing.md): tests, lint, visual playtest, bench, CI
- [docs/steam-integration.md](docs/steam-integration.md): the GodotSteam adapter and what
  was checked against the real client
- [docs/release.md](docs/release.md): Steam demo and DLC, SteamPipe, Google Play unlock,
  what needs the owner's accounts
- [docs/mobile.md](docs/mobile.md): Android and iOS builds, signing, the purchase
- [CLAUDE.md](CLAUDE.md): conventions for coding agents

## Third party

- [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) 6.2.3, MIT, in `addons/gdUnit4`
- [Unbounded](https://github.com/w3f/unbounded) display font, SIL Open Font License 1.1,
  license in `assets/fonts/OFL-Unbounded.txt`
- [Outfit](https://github.com/Outfitio/Outfit-Fonts) text font, SIL Open Font License 1.1,
  license in `assets/fonts/OFL.txt`

All art is drawn in code and all sounds are generated in code.

## License

All rights reserved. See [LICENSE](LICENSE).
