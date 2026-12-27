# Changelog

## 0.1.7 - 2026-12-27

- Fix `human-author doctor` reporting a repository as unprotected when the hooks are installed through pre-commit.

## 0.1.6 - 2026-12-26

- Use `#!/usr/bin/env sh` on the hook scripts so pre-commit can launch them on Git for Windows.

## 0.1.5 - 2026-12-26

- Add pre-commit hooks for the `commit-msg` and `prepare-commit-msg` stages.
- Add a composite GitHub Action that runs `human-author check` over a pull request or push.

## 0.1.4 - 2026-12-26

- Store and read `core.hooksPath` in a form Git for Windows can run, and convert Windows hook paths before chaining or inspecting them.

## 0.1.3 - 2026-12-26

- Make the test suite hermetic with a temporary `HOME`, `GIT_CONFIG_GLOBAL`, and `GIT_CONFIG_NOSYSTEM`.
- Warn from `install.sh --repo` when a global or system `core.hooksPath` would bypass the repository hooks, and report that state from `human-author doctor` and `human-author status`.

## 0.1.2 - 2026-12-26

- Refuse the Cursor cloud-agent identity `Cursor <noreply@cursor.com>` and strip that co-author trailer.

## 0.1.1 - 2026-12-26

- Rename the project to `human-authorship-hooks`. The command remains `human-author`.
- Detect audited author and co-author identities, including Claude Code, Grok Build, Mistral Vibe, Jules, and Copilot Autofix bots.
- Strip Copilot message notes and the `Copilot-Session:` trailer.
- Stop matching bare first names such as Claude and Devin unless the email is an attribution mailbox.

## 0.1.0 - 2026-12-26

Initial release.

- `prepare-commit-msg` and `commit-msg` hooks strip AI co-author trailers, attribution footers, and tool metadata from commit messages.
- `prepare-commit-msg` still runs when a tool commits with `--no-verify`.
- AI author or committer identities are refused by default, because git hooks cannot rewrite those fields.
- `human-author check` scans a commit range for CI, pre-push, or a server-side hook.
- Per-repo and global install, with chaining to existing hooks and backups. Uninstall restores those backups.
- Optional `Assisted-by:` disclosure trailer, off by default.
- Configurable allow and deny patterns through `git config`.
