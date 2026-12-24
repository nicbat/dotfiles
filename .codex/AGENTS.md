## Android emulator: use `droid`

All agents on this computer share one Android emulator and take turns. Never start
an emulator yourself, and never use Gradle's `install*` or `connected*` tasks: they
reach every connected device, including the person's phone.

1. Build first, without holding a turn: `droid build -- ./gradlew assembleDebug`. All
   Gradle builds and unit tests go through `droid build`, which limits how many run at
   once. Run it in the background; it waits for a slot, then builds.
2. `droid take --wait 1800` in the background, and do other work until it finishes.
   In the foreground, plain `droid take` waits 100 seconds; exit code 75 means still
   waiting, so run it again within 3 minutes. An agent that isn't waiting gets skipped.
3. `droid install app.apk`, `droid adb shell ...`, `droid shot [file.png]`.
4. `droid done` as soon as you stop testing, including before you edit code or rebuild.

For a test suite, install the APKs and run it in one turn, in the background:
`droid run --wait 1800 -- sh -c 'droid install app.apk test.apk && droid adb shell am instrument -w ...'`
It sets `ANDROID_SERIAL`. Add `--offline` or `--no-animations` (before `--`) if the tests
need them. If tests fail, it prints a folder with a screenshot and device log. For another Android version, add `--api N`.

A turn ends after 3 minutes without a `droid` command, or after 15 if someone is
waiting. App data stays between turns; device settings are reset, so set what
you need each turn. If the emulator seems broken, black or stuck, run
`droid restart`: it never cuts off another agent. Don't stop it any other way. If it is
missing something, ask the person.
