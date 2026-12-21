# Sygnalist

My job hunt, as an iPhone app. A Mac at home does the work and this is the remote for it.

- `Core/`: everything the app shares later with a widget and Siri. No screens. `cd Core && swift run corecheck` checks it
  (`./check.sh` does the same where SwiftPM won't start, on a Mac with only the Command Line Tools).
- `App/`: the screens. Swift and SwiftUI, no libraries.
- `AppTests/`: drives the app on made-up data in the iPhone simulator and takes a picture of every screen.
- `Fixtures/`: made-up jobs, companies and people. In the debug build only.
- `CONTRACT.md`: what the Mac sends and what it accepts.

The Xcode project isn't in here. `xcodegen` makes it from `project.yml`, on GitHub's Mac.

## The Mac's address

It is not in this repo and not in the download. Two ways to fill it in:

- **Before signing:** `tools/add-address.sh Sygnalist.ipa` asks for it and writes it into that copy of the app.
- **On the phone:** the app asks the first time it opens. Later it's under Settings, Sygnalist.

No job data, addresses or names in this repo.
