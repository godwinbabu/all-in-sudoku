# Contributing

Thanks for helping. Read this page before you open a pull request.

## Build and test

You need full Xcode, not only the Command Line Tools. The app needs iOS 18 or later.

1. Run `xcrun simctl list devices available` and pick an iPhone.
2. Build and run the unit tests:

```sh
xcodebuild -project PureSudoku.xcodeproj -scheme PureSudoku -destination 'platform=iOS Simulator,name=<simulator name>' test -only-testing:PureSudokuTests
```

3. Lint the files you changed with `swiftlint lint --quiet`. Do not mass-fix old warnings.

The Xcode project lists source files by hand. Add each new `.swift` file to `project.pbxproj`, or it is not compiled.

## Rules

- `CODESPEC.md` is the source of truth for behaviour. Read the sections your change touches. If your change conflicts with the spec, change the spec in the same pull request and say why.
- The app is offline. Add no network call, backend, analytics, tracking or cloud sync.
- Night is a core feature. While Night is on: no sound, no haptics, no bright flashes, and no fill brighter than the ink. Every screen, sheet included, uses the dark Night look. See `AGENTS.md` and `CODESPEC.md` 11.3 and 11.7.
- Tap targets are at least 44x44 pt.
- Put logic in `Engine/`, `Models/` and `ViewModels/`. Keep views simple.
- Tests are required. Add unit tests for each feature and a regression test for each bug. Add UI tests when a user-visible flow changes. Do not delete a test without a strong reason that the spec backs.

## Pull requests

1. Branch from `main`. Do not commit to `main`.
2. Keep each pull request small and on one topic.
3. Run the unit tests and make sure they pass.
4. Open the pull request. Fill in the template.
5. Reply to review comments. A maintainer merges when the checks pass and the review is done.

By contributing, you agree that your work uses the Apache License 2.0. The licence does not give you the app name or icon. See `TRADEMARKS.md`.
