# Changelog

## 0.1.0 - 2026-12-26

Initial release.

- `prepare-commit-msg` and `commit-msg` hooks strip AI co-author trailers, attribution footers, and tool metadata from commit messages.
- `prepare-commit-msg` still runs when a tool commits with `--no-verify`.
- AI author or committer identities are refused by default, because git hooks cannot rewrite those fields.
- `human-author check` scans a commit range for CI, pre-push, or a server-side hook.
- Per-repo and global install, with chaining to existing hooks and backups. Uninstall restores those backups.
- Optional `Assisted-by:` disclosure trailer, off by default.
- Configurable allow and deny patterns through `git config`.
