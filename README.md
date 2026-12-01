# Tiny Train Town

**[Play it in your browser](https://harry0052.github.io/tiny-train-town/)**: on a computer it runs inside a phone frame (use the mouse as a finger); on a phone it opens full screen. No install, nothing to sign up for.


An original collection-and-building mobile game built with **Godot 4.7** and
GDScript.

A little town lives on a train. The Farm Car grows wheat from water, the
Bakery Car turns wheat into bread, passengers in the Home Car pay a fare for
every loaf, and Cargo Cars make room in the hold. Load water and coal at the
station shed, collect what the carriages make, deliver to the station's
contract, and travel down the line to the next station. Add carriages, move
them about, uncouple them into the siding, and paint the train in the
liveries the contracts earn.

Portrait, fully offline. No accounts, ads, analytics or purchases.

| Home | First wheat | Passengers | Contract board | Add a carriage | On the move | Mill Town | Night Express |
|---|---|---|---|---|---|---|---|
| ![Home](store/screenshots/01_home.png) | ![Wheat](store/screenshots/02_first_wheat.png) | ![Passengers](store/screenshots/03_passengers.png) | ![Contract](store/screenshots/04_contract_board.png) | ![Add](store/screenshots/05_add_a_carriage.png) | ![Moving](store/screenshots/06_on_the_move.png) | ![Mill Town](store/screenshots/07_mill_town.png) | ![Night Express](store/screenshots/08_night_express.png) |

## Status

Release candidate for a first small launch. What that means precisely:

- **Verified here:** automated tests of the train rules (production only from
  real inputs, trays and hold that never lose anything, carriage ids through
  reordering and uncoupling, capped time away, contracts paid once, journeys
  and coal, save repair) including 5,000 random actions that check no wheat
  is ever lost or made from nothing; an automated play-through that drives
  every screen with real touch input at four screen sizes, with larger text,
  and on a notched phone, and times the first three touches; a 20-minute
  random-input soak; a balance report in which a reference player finishes
  the line; and a debug Android build. Numbers and raw evidence are in
  [docs/TEST_REPORT.md](docs/TEST_REPORT.md).
- **Not verified here:** play on a physical phone or tablet, whether new
  players really understand what to do within 15 seconds (the blueprint's
  T06 is timed by the play-test bot but needs watching real people), frame
  rate on real hardware, and how the sound actually sounds. See
  [docs/MANUAL_TEST.md](docs/MANUAL_TEST.md).
- **Needs you:** developer accounts, signing keys, a final bundle identifier and
  the store submission itself. See [docs/EXPORT.md](docs/EXPORT.md).

Known issues are listed, with priorities, in [docs/BUGS.md](docs/BUGS.md).

## How to play

- **Load** at a station: water into the hold, coal into the engine's tender.
  The shed refills by itself, so the train can never be stranded.
- Carriages work on their own. A **bubble** over a carriage shows what is on
  its tray: tap it to collect into the hold (fares go straight to the wallet),
  or tap **Collect all**. A full tray stops a carriage; a full hold keeps the
  rest on the tray. Nothing is ever thrown away.
- **Deliver** hands over what the station's contract wants; part deliveries
  are kept. A completed contract pays coins, opens the next station and earns
  a new paint for the train.
- **Travel** to an open station. Each stop along the line costs one coal.
- Tap the empty **connector** behind the last carriage to add one; tap a
  carriage to move it along the train or uncouple it; tap the engine to paint
  the train. Swipe sideways to look along it.

| Carriage | Takes | Makes | Every | Costs |
|---|---|---|---|---|
| Farm Car | 1 water | 1 wheat | 10 s | 20 |
| Bakery Car | 2 wheat | 1 bread | 14 s | 30 |
| Home Car | 1 bread | a 6-coin fare | 30 s | 25 |
| Cargo Car | - | 12 more places in the hold | - | 15 |

| Station | Contract | Reward |
|---|---|---|
| Meadow Halt | 6 wheat | 30 coins, Mill Town, Mint paint |
| Mill Town | 6 bread | 45 coins, Seaside Pier, Brass paint |
| Seaside Pier | 10 bread and 6 wheat | 80 coins, Night Express paint |

## Run it

1. Install [Godot 4.7.x](https://godotengine.org/download) (standard build).
2. Open `project.godot` in the editor and press Play, or from a terminal:

```bash
godot --path .
```

## Tests

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

The second command exits non-zero if any test fails. The automated
play-through needs a display (use `xvfb-run` on a headless box):

```bash
tools/run_bot.sh bot_smoke.gd /tmp/train-shots 390x844
```

`tools/collect_evidence.sh` runs everything and refreshes `docs/evidence/`;
`tools/make_test_report.py` then rebuilds `docs/TEST_REPORT.md` from it.

## Project layout

```text
main.tscn               boot scene
scenes/                 home, train (thin wrappers around scripts/ui)
scripts/core/           boot, palette, content loading, the save model
scripts/game/           the train rules and the reference player (no rendering code)
scripts/ui/             screens, the train view, HUD, sheets, panels and all drawing code
kit/                    shared foundation: save file, audio, screen flow, clock, widgets, test tools
data/                   tuning.json, wagons.json, stations.json
assets/                 font (OFL), synthesised audio, icons
tests/                  headless tests and play-test bot scenarios
tools/                  content and asset tools (audio, icons, balance report, evidence, report)
docs/                   test report, device test plan, export steps, store listing, bugs
```

The rules never touch nodes or the clock: `scripts/game/train.gd` is told what
time it is and what the player did, and changes the saved train in place, so
production, journeys and time away work the same at any frame rate and can be
acted out in tests.

## Tuning and content

- Balance numbers are in `data/tuning.json`; carriages, recipes and prices in
  `data/wagons.json`; stations, sheds, contracts and liveries in
  `data/stations.json`.
- After changing them, check that the line can still be finished:

```bash
godot --headless --path . --script res://tools/train_report.gd
```

- Sound is rendered by `tools/make_audio.py`; icons by `tools/make_icons.gd`.

## Browser preview

The playable page linked at the top is the game's real web export (Godot,
single-threaded, so it runs on plain static hosting) inside a phone-frame page.
It lives on the `gh-pages` branch and is served by GitHub Pages. To rebuild it:

```bash
tools/make_web_preview.sh /tmp/preview
```

Then commit the contents of that folder to `gh-pages`. Progress in the browser
is saved in the browser's own storage.

## Credits and licences

Game design, code, art and audio in this repository are original to this
project. See [LICENSE.md](LICENSE.md) for terms and third-party notices
(Godot Engine, and the Baloo 2 font under the SIL Open Font License). The
design brief this was built from is kept as [GAME_BLUEPRINT.md](GAME_BLUEPRINT.md).
