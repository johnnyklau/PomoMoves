# CI/CD for PomoMoves

- **CI** (continuous integration): every push and pull request is built and tested
  automatically.
- **CD** (continuous delivery): a release is built, signed and uploaded to TestFlight
  or the App Store without manual Xcode clicking.

This repo has CI. CD is described here so you can set it up yourself.

## What's different about iOS

Compared with web or backend CI, four things make iOS harder:

1. **It needs macOS.** Builds need Xcode, which only runs on a Mac. Hosted macOS
   runners cost more and are slower than Linux ones (GitHub bills macOS minutes at a
   higher rate on private repos; public repos like this one run free).
2. **The Xcode version matters.** The runner's Xcode must support your project
   format and Swift version. Workflows pick an Xcode explicitly.
3. **Simulators are slow and flaky.** Booting a simulator and launching an app host
   adds a minute or more and sometimes hangs. Modern projects keep most tests
   *off* the simulator (here: the `PomoCore` package, tested with `swift test`).
4. **Code signing.** Anything that runs on a real device or goes to Apple must be
   signed with a certificate and a provisioning profile tied to your Apple
   Developer account. This is the main difficulty in iOS CD.

## CI in this repo

`.github/workflows/ci.yml` runs on pushes to `main`, on pull requests, and on demand.
Two jobs run in parallel on every run, and a third runs after a merge to `main`:

| Job | Runs | Why |
|---|---|---|
| `core` | `scripts/test.sh core` → `swift test` on PomoCore | Fast feedback on the logic, with no simulator |
| `ios` | `scripts/test.sh ios` → builds the app and widget, runs `PomoMovesTests` on a simulator | Proves the real app still compiles and links, and runs the few sandbox-dependent tests |
| `ui` | `scripts/test.sh ui` → runs `PomoMovesUITests` on a simulator, only on pushes to `main` and manual runs | Drives the real UI end to end without slowing down pull requests |

Things to notice:
- **No signing in CI.** Simulator builds don't need it, so the script passes
  `CODE_SIGNING_ALLOWED=NO`. CI therefore needs no secrets at all.
- **The same script runs locally and in CI.** Whatever passes on your Mac should
  pass in CI. The workflow file stays thin.
- **`concurrency` cancels outdated runs** when you push again, which saves macOS minutes.
- **The simulator job only runs when app code changes.** A small `changes` job diffs
  the push or PR. Docs, README and `AppStoreAssets` changes skip it, and the skipped
  job still counts as passing for branch protection.
- **Caching.** SwiftPM's `.build` and Xcode's DerivedData are cached between runs.
  Most of the gain is precompiled SDK modules; a fresh checkout still recompiles the
  app's own sources.
- **UI tests run after merge, not on pull requests.** XCUITests are the slowest layer,
  so the `ui` job isn't a PR check. The tests launch the app with `-ui-testing`, which
  starts from a fresh in-memory library and creates no real notifications.

**`main` is protected**: both CI checks must pass before a PR can merge, and
force-pushes and branch deletion are blocked. As the repo admin you can still
override in an emergency.

## CD: the modern options

### Building blocks

| Piece | What it is |
|---|---|
| `xcodebuild archive` | Builds a release `.xcarchive` |
| `xcodebuild -exportArchive` | Signs and exports it. With `destination: upload` in `ExportOptions.plist` it uploads straight to App Store Connect. |
| App Store Connect API key | A `.p8` key, plus a key ID and issuer ID, that lets automation talk to Apple without your password or 2FA. Create it in App Store Connect → Users and Access → Integrations. |
| Automatic signing with `-allowProvisioningUpdates` | With an API key, Xcode creates and fetches certificates and profiles itself (cloud-managed signing). There are no certificate files to copy around. |
| Build number | Every upload needs a higher `CURRENT_PROJECT_VERSION`. CI usually sets it from the run number. `MARKETING_VERSION` (1.0.3) stays a deliberate human choice. |
| TestFlight | Uploads land here first. You test them, then submit for App Store review in App Store Connect. |

Older guides use **fastlane** (`match` for signing, `gym`/`pilot` for build and upload).
It still works and is popular in larger teams, but it's a Ruby toolchain to maintain.
For a solo app, plain `xcodebuild` with an API key, or Xcode Cloud, is simpler.

### Option A: Xcode Cloud (simplest)

Apple's own CI/CD, built into Xcode and App Store Connect.

- **Setup:** Xcode → Product → Xcode Cloud → Create Workflow. Grant GitHub access,
  pick the `PomoMoves` scheme, and add a start condition (for example, tags matching
  `v*`). Add the actions Test, then Archive (iOS), then a post-action to TestFlight.
- **Signing:** handled entirely by Apple. This is its biggest advantage.
- **Cost:** the Apple Developer Program includes a monthly allowance of compute hours.
- **Trade-off:** less flexible, configured mostly through a UI, and tied to Apple's
  ecosystem. Custom steps go in `ci_scripts/ci_post_clone.sh` and similar scripts.

### Option B: GitHub Actions to TestFlight (most to learn)

The same platform as the CI here, so everything lives in one place.

1. Create an App Store Connect API key with the **App Manager** role and download the `.p8`.
2. Add repository secrets: `ASC_KEY_ID`, `ASC_ISSUER_ID`, and `ASC_KEY_P8` (the file
   contents, base64-encoded).
3. Add a release workflow triggered by pushing a tag like `v1.0.3`:

```yaml
# .github/workflows/release.yml: a sketch, not yet run against this repo
on:
  push:
    tags: ["v*"]
jobs:
  testflight:
    runs-on: macos-26
    steps:
      - uses: actions/checkout@v5
      - run: sudo xcode-select -s "$(ls -d /Applications/Xcode_*.app | sort -V | tail -1)"
      - run: scripts/test.sh core
      - name: Write API key
        run: echo "${{ secrets.ASC_KEY_P8 }}" | base64 --decode > "$RUNNER_TEMP/key.p8"
      - name: Archive
        run: |
          xcodebuild archive -scheme PomoMoves -destination 'generic/platform=iOS' \
            -archivePath "$RUNNER_TEMP/PomoMoves.xcarchive" \
            CURRENT_PROJECT_VERSION=${{ github.run_number }} \
            -allowProvisioningUpdates \
            -authenticationKeyPath "$RUNNER_TEMP/key.p8" \
            -authenticationKeyID "${{ secrets.ASC_KEY_ID }}" \
            -authenticationKeyIssuerID "${{ secrets.ASC_ISSUER_ID }}"
      - name: Export and upload to TestFlight
        run: |
          xcodebuild -exportArchive -archivePath "$RUNNER_TEMP/PomoMoves.xcarchive" \
            -exportOptionsPlist ExportOptions.plist -exportPath "$RUNNER_TEMP/export" \
            -allowProvisioningUpdates \
            -authenticationKeyPath "$RUNNER_TEMP/key.p8" \
            -authenticationKeyID "${{ secrets.ASC_KEY_ID }}" \
            -authenticationKeyIssuerID "${{ secrets.ASC_ISSUER_ID }}"
```

`ExportOptions.plist` (committed at the repo root) would contain `method` =
`app-store-connect`, `destination` = `upload`, and your `teamID`.

**Trade-off:** more moving parts (keys, secrets, Xcode selection), but you control
and understand every step, and it's the same pattern used in most professional setups.

### Which one?

For learning, do **Option B**: each step maps to something you'd otherwise click in
Xcode, so you see the whole pipeline. If you just want hands-off releases, Xcode Cloud
gets you there fastest. Either way, the release ritual becomes:

1. Work through [the release checklist](release-checklist.md), bump `MARKETING_VERSION`,
   and merge to `main` with CI green.
2. Tag the commit: `git tag v1.0.3 && git push origin v1.0.3`.
3. The build arrives in TestFlight. Test it, then submit for review in App Store Connect.

## Release hygiene worth adopting

- **Tag every release** (`v1.0.2`, and so on) so you can always see what shipped.
- **Keep version numbers honest.** Bump `MARKETING_VERSION` (now 1.0.2) for each release.
- **Watch crashes** in Xcode → Organizer → Crashes (free, from TestFlight and App Store users).
- **Keep secrets out of git.** `.gitignore` already blocks `*.p8`, `*.p12` and
  `*.mobileprovision`.
