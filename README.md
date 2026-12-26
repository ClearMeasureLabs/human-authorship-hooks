# human-authorship-hooks

Git hooks that keep the recorded author of every commit a person. The command name is `human-author`.

AI coding tools add their own names to commits: `Co-authored-by: Claude <noreply@anthropic.com>`, `Co-authored-by: Cursor`, `Co-authored-by: Copilot`, `Co-authored-by: Codex`, `Co-authored-by: Junie`, `(aider)` on the author and committer names, and `Generated with ...` footers. Some cloud agents go further and put the agent itself in as the commit author. None of that is an authorship decision. The person who decides to make the change and chooses to commit it is the author, whatever software is in that person's tool belt.

This project is `human-authorship-hooks`, intended for the Clear Measure Labs GitHub organization. License: MIT. Copyright Clear Measure. The installed command and git config namespace stay `human-author`.

**This is not legal advice.** Have counsel review it.

## Purpose

Copyright law backs this up:

- The Constitution gives Congress power to secure rights "to authors". U.S. Const. art. I, § 8, cl. 8. https://www.law.cornell.edu/constitution/articlei
- "Copyright protection subsists ... in original works of authorship fixed in any tangible medium of expression". 17 U.S.C. § 102(a). https://www.law.cornell.edu/uscode/text/17/102
- "Copyright in a work protected under this title vests initially in the author or authors of the work." 17 U.S.C. § 201(a). https://www.law.cornell.edu/uscode/text/17/201
- For a work made for hire, "the employer or other person for whom the work was prepared is considered the author". 17 U.S.C. § 201(b). The Copyright Act does not define "author". Its § 101 definition of "anonymous work" speaks of a "natural person" identified as author. https://www.law.cornell.edu/uscode/text/17/101
- "As a general rule, the author is the party who actually creates the work, that is, the person who translates an idea into a fixed, tangible expression entitled to copyright protection." Community for Creative Non-Violence v. Reid, 490 U.S. 730, 737 (1989). https://www.law.cornell.edu/supremecourt/text/490/730
- "The Creativity Machine cannot be the recognized author of a copyrighted work because the Copyright Act of 1976 requires all eligible work to be authored in the first instance by a human being." Thaler v. Perlmutter, No. 23-5233 (D.C. Cir. Mar. 18, 2025), cert. denied, No. 25-449 (U.S. Mar. 2, 2026). https://en.wikisource.org/wiki/Thaler_v._Perlmutter_(D.C._Cir._2025) and https://www.supremecourt.gov/docket/docketfiles/html/public/25-449.html The same opinion says the Act treats machines "as mechanisms that assist authors, rather than as authors themselves."
- The Copyright Office tells registration applicants: "Applicants should not list an AI technology or the company that provided it as an author or co-author simply because they used it when creating their work." 88 Fed. Reg. 16190, 16193 (Mar. 16, 2023). https://www.federalregister.gov/documents/2023/03/16/2023-05321/copyright-registration-guidance-works-containing-material-generated-by-artificial-intelligence
- "The use of AI tools to assist rather than stand in for human creativity does not affect the availability of copyright protection for the output." U.S. Copyright Office, Copyright and Artificial Intelligence, Part 2: Copyrightability (Jan. 29, 2025). https://www.copyright.gov/ai/Copyright-and-Artificial-Intelligence-Part-2-Copyrightability-Report.pdf

One nuance on "person": the Dictionary Act says "the words 'person' and 'whoever' include corporations, companies, associations, firms, partnerships, societies, and joint stock companies, as well as individuals" (1 U.S.C. § 1, https://www.law.cornell.edu/uscode/text/1/1). So a company can be a "person", and under work made for hire an employer, including a company, is "considered the author". That is still a human-created work whose authorship the statute assigns to the employer. It does not make a tool or its vendor an author.

So the purpose of this tool is to comply with the law when we record the author of a document change: the commit records the person who made it, or that person's employer where the work is made for hire, and not a third-party tool or company.

## Install

Requirements: Git and a POSIX shell. On Windows, run the commands from Git Bash. There is no runtime beyond Git.

Clone this repository, then install into the repository you want to protect:

```sh
sh install.sh --repo
```

Install for every repository of the current user:

```sh
sh install.sh --global
```

Global install copies the toolkit to `$HOME/.human-author` and sets `core.hooksPath` to that hooks directory. A previous `core.hooksPath` is remembered and chained. Repository hooks under `.git/hooks` are still chained, so a global install does not hide them.

Git runs hooks from `core.hooksPath` when that is set, and ignores `.git/hooks`. A global or system `core.hooksPath` therefore bypasses a `--repo` install. `install.sh --repo` warns when that happens and prints the fix. Prefer `sh install.sh --global` in that case, because the global install chains the existing hooks directory. The other fix is to point this repository at its own hooks:

```sh
git config --local core.hooksPath "$(git rev-parse --git-common-dir)/hooks"
```

That local setting makes Git use the repository hooks. Global hooks then do not run in this repository unless something chains them.

On Git for Windows, `core.hooksPath` must be a Windows path such as `C:/Users/you/.config/git/hooks`. Git for Windows does not treat a Git Bash path such as `/tmp/hooks` as that directory. `install.sh --global` stores a Windows path.

Check which hooks Git will actually run:

```sh
human-author doctor
human-author status
```

`doctor` and `status` report the install, the effective `core.hooksPath` and whether it came from local, global, or system config, and whether a repository install is bypassed.

### pre-commit

Install the [pre-commit](https://pre-commit.com) framework, then add this to `.pre-commit-config.yaml`:

```yaml
default_install_hook_types:
  - commit-msg
  - prepare-commit-msg

repos:
  - repo: https://github.com/ClearMeasureLabs/human-authorship-hooks
    rev: v0.1.0
    hooks:
      - id: human-author-commit-msg
      - id: human-author-prepare-commit-msg
```

```sh
pre-commit install --hook-type commit-msg --hook-type prepare-commit-msg
```

`default_install_hook_types` makes a plain `pre-commit install` install those same hook types. `human-author-commit-msg` strips AI trailers. `human-author-prepare-commit-msg` refuses an AI author or committer identity, and it still runs when `git commit --no-verify` skips `commit-msg`. On Windows, run these commands from Git Bash. `pre-commit install` refuses to install while `core.hooksPath` is set.

### GitHub Action

The repository is a composite action. Check the commits in a pull request or a push:

```yaml
name: Human author
on:
  pull_request:
  push:
jobs:
  authorship:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: ClearMeasureLabs/human-authorship-hooks@v0.1.0
```

`fetch-depth: 0` is required so the base and head commits are present. A pull request scans `base..head`. A push scans `before..after`.

Optional inputs:

```yaml
      - uses: ClearMeasureLabs/human-authorship-hooks@v0.1.0
        with:
          range: origin/main..HEAD
          mode: fail
```

`range` overrides the range chosen from the event. `mode` is `fail` (default) or `warn`. A failing check writes the offending commits to the job log and to the step summary.

Uninstall:

```sh
sh uninstall.sh --repo
sh uninstall.sh --global
```

Uninstall restores hooks saved as `<hook>.human-author-orig`. It does not delete your hooks.

Existing hooks are never overwritten in place. If `commit-msg` already exists, install moves it to `commit-msg.human-author-orig` and the new hook runs that original hook first, then strips AI attribution.

## How it works

Git runs hooks in this order for a normal commit: `pre-commit`, `prepare-commit-msg`, `commit-msg`.

- `prepare-commit-msg` cleans the message and checks author and committer identity. Git does not let `--no-verify` skip this hook, so it still runs when a tool commits with `--no-verify`. Aider does that by default.
- `commit-msg` cleans the message again after the editor, so a trailer added while editing is still removed. `--no-verify` skips `commit-msg`, which is why the same cleanup also lives in `prepare-commit-msg`.
- `pre-push` can scan outgoing commits when `human-author.checkOnPush` is true. It is off by default.

The cleaner looks only at the trailing attribution region of the message, using the same shape as `git interpret-trailers`: a trailer block is not the title paragraph, keys are case-insensitive, and a continuation line starts with a space. It also removes standalone attribution footers such as `Generated with Claude Code` and `Made with Cursor`.

It does not scan the body for tool names. A sentence that mentions Copilot or Claude stays.

### What is stripped by default

Attribution, removed because it names a tool or vendor as an author or as the maker of the commit:

- `Co-authored-by:` / `Co-Authored-By:` (any case) when the email is a known attribution mailbox or bot account, or the name is a qualified product or bot name
- `Generated-by:`, `Made-with:`, `Made-By:`
- Footer lines such as `🤖 Generated with [Claude Code](...)`, `Generated with ...`, `Made with Cursor`
- Message notes `(Commit message generated by Copilot)` and `> This content was generated by AI/Copilot.`
- An `aider:` prefix on the subject line

Matching prefers emails and bot accounts. A bare first name such as `Claude` or `Devin` is not treated as an AI identity unless the email is an attribution mailbox.

Metadata, removed by default because these trailers exist to point the commit at an AI session. They are not co-author credits. Keep them with `human-author.stripMetadata=false`:

- `Claude-Session:`
- `Copilot-Session:`
- `Agent-Logs-Url:`

Left alone:

- Human co-authors, including `Co-authored-by: Jan Kotas <jkotas@microsoft.com>`
- `Signed-off-by:` and other human trailers
- Non-AI bots such as Dependabot, unless you add a deny pattern
- Human names, including `Devin Dooley`, `Devin Wong`, `Smail AIDER`, `Jean-Claude Paquin`, and `Claude Dupont`
- Prose such as `Claude's Gifts to the World`
- A vendor employee using a staff address, such as `jane@anthropic.com`

### Author identity

Hooks cannot rewrite `GIT_AUTHOR_NAME`, `GIT_AUTHOR_EMAIL`, `GIT_COMMITTER_NAME`, or `GIT_COMMITTER_EMAIL` for the commit being created. Those values are already chosen when the hook runs.

The reliable action is to **refuse the commit** and say how to fix the identity. A silent rewrite is not available from a hook, and amending after the fact would change the commit hash and race with other hooks.

Default `human-author.identityAction=refuse`. Other values:

- `warn` prints the same explanation and lets the commit proceed
- `off` skips the identity check

The check treats these as AI identities:

- A name ending in ` (aider)`
- Agent account names such as `Claude Code`, `Cursor`, `Cursor Agent`, `Copilot`, `copilot-swe-agent[bot]`, and `anthropic-code-agent[bot]`
- Known agent emails, including `claude@anthropic.com`, `noreply@anthropic.com`, `cursoragent@cursor.com`, `noreply@cursor.com`, and GitHub noreply addresses for Copilot, Claude, Codex, and other coding-agent bots
- A bare first name such as `Claude` or `Devin` is refused only when the email is one of those attribution mailboxes

Aider can be told not to tag names:

```sh
aider --no-attribute-author --no-attribute-committer --git-commit-verify
```

`--git-commit-verify` also lets `commit-msg` run. Even without it, `prepare-commit-msg` still refuses an `(aider)` author or committer.

Cloud agents that commit on a server never run local hooks. Use the check command in CI for those commits. Changing the author of a commit that already exists requires a history rewrite, which this tool does not do.

## Check mode

Scan commits and fail if any still carry AI attribution or an AI identity:

```sh
human-author check HEAD
human-author check origin/main..HEAD
```

`bin/human-author` is in this repository. After a global install it is also at `$HOME/.human-author/bin/human-author`. After a per-repo install it is at `.git/human-author/bin/human-author`.

Example GitHub Actions step:

```yaml
- name: Check commit authorship
  run: sh /path/to/human-author/bin/human-author check origin/${{ github.base_ref }}..HEAD
```

Example pre-receive use: run `human-author check` over the pushed range on the server. Local hooks cannot see commits created by a hosting provider's merge button or by a cloud agent.

To run the same scan before `git push`:

```sh
git config human-author.checkOnPush true
```

## Configuration

All settings are git config keys. Set them per repository, or with `--global`.

| Key | Default | Meaning |
| --- | --- | --- |
| `human-author.enabled` | `true` | Turn the hooks off without uninstalling |
| `human-author.stripTrailers` | `true` | Strip AI `Co-authored-by` and attribution trailers |
| `human-author.stripFooters` | `true` | Strip `Generated with` / `Made with` footer lines |
| `human-author.stripMetadata` | `true` | Strip `Claude-Session` and `Agent-Logs-Url` |
| `human-author.stripAiderPrefix` | `true` | Strip a leading `aider:` on the subject |
| `human-author.identityAction` | `refuse` | `refuse`, `warn`, or `off` |
| `human-author.assistedBy` | `false` | Add a non-author `Assisted-by:` trailer for each stripped tool |
| `human-author.assistedByTrailer` | `Assisted-by` | Trailer key used for that disclosure |
| `human-author.checkOnPush` | `false` | Fail `pre-push` when outgoing commits have AI attribution |
| `human-author.allowName` | | Regex; matching co-author or identity names are kept |
| `human-author.allowEmail` | | Regex; matching emails are kept |
| `human-author.denyName` | | Regex; matching names are treated as AI |
| `human-author.denyEmail` | | Regex; matching emails are treated as AI |
| `human-author.deny` | | Regex matched against the whole trailer value |

`allow*`, `deny*`, and `deny` may be set more than once:

```sh
git config --add human-author.denyEmail 'bot@example\.corp'
git config --add human-author.allowName '^Claude Dupont$'
```

Allow wins over deny.

Optional disclosure, off by default, for a project or employer that asks for AI-use disclosure without listing the tool as an author:

```sh
git config human-author.assistedBy true
```

That replaces stripped attribution with trailers such as `Assisted-by: Claude`. `Assisted-by` is not a co-author credit.

## Detected patterns

Qualified names and bot accounts: Claude Code, Claude Opus/Sonnet/Haiku, Copilot, GitHub Copilot, Copilot App, Copilot Autofix powered by AI, Cursor, Cursor Agent, Grok Build, Codex, Junie, aider, Gemini, Jules, `google-labs-jules[bot]`, `gemini-code-assist[bot]`, `chatgpt-codex-connector[bot]`, `anthropic-code-agent[bot]`, Windsurf, Amazon Q, Devin AI, Mistral Vibe, and similar names in `lib/ha-match.sh`. Bare first names are not matched on their own.

Emails: `noreply@anthropic.com`, `claude@anthropic.com`, `cursoragent@cursor.com`, `noreply@cursor.com`, `copilot@github.com`, `noreply@openai.com`, `codex@openai.com`, `vibe@mistral.ai`, `junie@jetbrains.com`, `aider@aider.chat`, and GitHub noreply addresses for Copilot (`223556219+Copilot@...`, `198982749+Copilot@...`, `175728472+Copilot@...`), Claude (`242468646+Claude@...`), Codex (`242516109+Codex@...`), Devin, Jules, and Copilot Autofix bots `github-advanced-security[bot]` and `github-code-quality[bot]`.

Add anything new with `human-author.denyName` or `human-author.denyEmail`.

## Limits

A commit trailer is not a legal finding about authorship, and removing one does not change who actually authored the content. Stripping trailers does not remove the Copyright Office rule that applicants disclose and disclaim more-than-de-minimis AI-generated content when they register a work. Some projects and employers require AI-use disclosure. Check their policies before turning this on. This is not legal advice; have counsel review it.

Other limits:

- Local hooks do not run for commits created on a server, including many cloud-agent commits and hosting-provider squash merges.
- Hooks cannot change author or committer fields. An AI identity is refused, not rewritten.
- `--no-verify` skips `commit-msg` and `pre-commit`. Cleanup and the identity check still run in `prepare-commit-msg`.
- A one-line commit message is the title paragraph. Git does not treat that line as a trailer block, and neither does this tool.
- Name matching is deliberately narrow so a human co-author is not removed. A new tool that uses an unknown name and email needs a deny pattern until the built-in list is updated.
- This tool does not rewrite history that already contains AI attribution. Use `human-author check` to find those commits.
- A global or system `core.hooksPath` makes Git ignore `.git/hooks`. A repository install does not run until that override is removed, replaced by `install.sh --global`, or superseded by a local `core.hooksPath`. `human-author doctor` reports this.

## Tests

```sh
sh tests/run.sh
```

The suite sets `HOME`, `GIT_CONFIG_GLOBAL`, and `GIT_CONFIG_NOSYSTEM` to a temporary directory so a machine-wide `core.hooksPath` cannot change the results.

## License

MIT. See [LICENSE](LICENSE). Copyright Clear Measure.
