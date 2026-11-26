# Known issues and open risks

Priorities: **P0** blocks release, **P1** should be resolved before a public
launch, **P2** is polish. Nothing here is hidden behind a passing test.

## P0

None known.

## P1

| # | Issue | Why it matters | What to do |
|---|---|---|---|
| 1 | Never run on a physical phone or tablet. | Tapping bubbles on a moving train, swiping along it and reading the carriage interiors depend on a real screen and real fingers. Everything was tested with scripted touches on a software renderer. | Run `docs/MANUAL_TEST.md` on real devices. |
| 2 | "Understood within 15 seconds" (T06) is only timed for the bot. | The play-test bot follows the guide and finishes the three guided touches in about 6 seconds of play, but whether a new person understands is a question for watching people. | Watch five new players; note where they hesitate. |
| 3 | Audio has not been listened to by a person. | All sounds and the travelling tune are synthesised by code and checked only numerically. | Listen on a phone speaker and headphones; tune `tools/make_audio.py`. |
| 4 | Bundle identifier is a placeholder (`com.harry0052.tinytraintown`). | It cannot be changed after the first store upload. | Decide the final id before uploading. |
| 5 | Only a debug-signed APK was built. | Store builds need a release keystore and a Mac with Xcode for iOS. | Follow `docs/EXPORT.md`. |

## P2

| # | Issue | Notes |
|---|---|---|
| 6 | The pace has only been played by a script. | The reference player finishes the line in about eleven minutes (`docs/train_report.txt`); between deliveries there is waiting, which the blueprint names as the top risk. Shed refill and recipe times are first guesses. |
| 7 | Launch content is the blueprint's release set: four carriage types, three stations, two recipes, three contracts, liveries. | Biomes beyond three, postcards beyond a list, and the customisable observation car are not built. |
| 8 | Once every contract is done there is nothing new to do. | The train keeps running, and carriages and paint can still be changed. |
| 9 | Production while away uses the device clock. | Offline by design; at most three hours count per absence; a clock set back loses nothing. |
| 10 | The carriage shown at the left edge after panning can be cut in half. | Swiping moves freely; there is no snapping to whole carriages. |
| 11 | "Larger text" applies from the next screen, not instantly. | A toast says so. |
| 12 | English only. | All text is in code and data. |
| 13 | The debug APK manifest lists `android.permission.DUMP` (from Godot's debug template). | Confirm it is absent from the release build's manifest. |
| 14 | Safe-area insets were only exercised with simulated values. | Check on a notched device. |
