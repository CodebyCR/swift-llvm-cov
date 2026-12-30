# Contributing

Issues and pull requests are welcome; please write them in English. Before opening a pull request:

1. Enable the pre-commit hook once per clone, so staged Swift files are formatted:

   ```sh
   git config core.hooksPath .githooks
   ```

2. Make sure everything the CI checks passes locally:

   ```sh
   swiftlint lint --strict
   scripts/swift-format.sh lint
   swift test
   ```

See [`AGENTS.md`](AGENTS.md) for the full set of rules.
