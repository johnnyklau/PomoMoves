# Release checklist

Work through this before each release. The automated tests can't cover the device checks, so run those on a real iPhone with the release build.

- [ ] `scripts/test.sh all` and `scripts/test.sh ui` pass.
- [ ] Force-quit mid-session, then reopen. No Live Activity is left behind and no late "Time's up" alert arrives.
- [ ] On a fresh install, the notification prompt appears on the first Start, not at launch.
- [ ] Lock the phone during a break. The Lock Screen shows "Free rest" and the "Rest time's up" notification arrives.
- [ ] The Dynamic Island shows the countdown, then "Time's up!".
- [ ] While editing an exercise, record a video with the camera. It stays, with a remove button.
- [ ] Pick the same library photo twice. It reloads.
- [ ] Pick a video but don't save. Swiping the form down doesn't close it; only Cancel or Save does.
- [ ] Bump `MARKETING_VERSION` and the build number (`CURRENT_PROJECT_VERSION`).
