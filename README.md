# PomoMoves

[![CI](https://github.com/johnnyklau/PomoMoves/actions/workflows/ci.yml/badge.svg)](https://github.com/johnnyklau/PomoMoves/actions/workflows/ci.yml)

A Pomodoro timer that gets you moving. Work for 25 minutes, then PomoMoves reveals
one quick bodyweight exercise for your break, picked from the ones you haven't done
in a while.

**[Download on the App Store](https://apps.apple.com/us/app/pomomoves/id6798437558)**

<p>
  <img src="AppStoreAssets/Screenshots/01-Home.png" width="200" alt="Home screen">
  <img src="AppStoreAssets/Screenshots/03-Focus.png" width="200" alt="Focus timer">
  <img src="AppStoreAssets/Screenshots/04-Reveal.png" width="200" alt="Break exercise reveal">
</p>

## Features

- 25-minute focus rounds and 5-minute movement breaks, with pause and skip-ahead
- A weighted random picker that favours exercises you haven't done recently
- Your own exercise library, with an optional photo or short video for each move
- Live countdown on the Lock Screen and in the Dynamic Island
- A notification when focus or break time is up
- No account, ads or analytics. Everything stays on the device.

## Requirements

- Xcode 26 or later (Swift 6.2+), on macOS
- iOS 17 or later, on iPhone

## Getting started

```sh
git clone https://github.com/johnnyklau/PomoMoves.git
cd PomoMoves
open PomoMoves.xcodeproj
```

Pick the **PomoMoves** scheme and an iPhone simulator, then run. To run on a real
device, set your own team under *Signing & Capabilities* for the `PomoMoves` and
`PomoMovesWidgetExtension` targets.

## Tests

```sh
scripts/test.sh        # app logic (PomoCore) on the Mac, a few seconds
scripts/test.sh all    # plus the app build and simulator-hosted tests, before committing
```

Most logic lives in the `PomoCore` Swift package so it can be tested with
`swift test` without a simulator. See [docs/testing.md](docs/testing.md).

## Project docs

- [Architecture](docs/architecture.md): how the app is put together
- [Testing](docs/testing.md): test layers and rules
- [CI/CD](docs/ci-cd.md): what runs on GitHub, and how releases could be automated

## Roadmap

- Prompts that liven up the focus screen (including while paused)
- Possibly: generated demo media for exercises

## Support

Found a bug or have an idea? [Open an issue](https://github.com/johnnyklau/PomoMoves/issues)
or email johnny.kh.lau@gmail.com.

## License

Copyright © Johnny Lau. All rights reserved. The source is public for reference,
but no license is granted to copy, modify or redistribute it.
