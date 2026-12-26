# Contributing

`human-authorship-hooks` keeps commit authorship human. The command name is `human-author`.

## Requirements

- Git
- A POSIX shell (`sh`, Git Bash on Windows)
- No other runtime dependencies

## Tests

From the repository root:

```sh
sh tests/run.sh
```

The suite creates temporary repositories. It sets `HOME`, `GIT_CONFIG_GLOBAL`, and `GIT_CONFIG_NOSYSTEM` to a temporary directory, so it does not read or change your real global git config. One test then sets its own global `core.hooksPath` to confirm that a repository install warns and that `human-author doctor` reports the bypass.

On Linux, also run the suite with `dash` if it is installed:

```sh
dash tests/run.sh
```

The pre-commit integration test needs Python and network access to install `pre-commit` into a temporary virtualenv:

```sh
sh tests/pre-commit.sh
sh tests/action.sh
```

## What to preserve

- Human `Co-authored-by:` lines stay.
- Non-AI bots such as Dependabot stay unless a deny pattern says otherwise.
- Prose that merely mentions a tool stays.
- Existing user hooks are backed up and chained, never deleted.

## Adding a tool

1. Add the tool's trailer, footer, or identity to the matchers in `lib/ha-match.sh`.
2. Add a fixture under `tests/fixtures/` and assertions in `tests/run.sh`.
3. Document the pattern in `README.md`.

Match the product name or a known attribution address. Do not match a bare substring inside a person's name.

## Pull requests

Keep changes focused. Run the test suite before opening a pull request. This project is not legal advice; do not add legal claims beyond the cited sources in the README.
