<p align="center">
  <img src="docs/icon.png" width="160" alt="Alter icon">
</p>

<h1 align="center">Alter</h1>

<p align="center"><b>Run multiple Claude accounts on one Mac, side by side.</b><br>
A tiny macOS app that opens Claude Desktop signed in to the account you pick: work, personal, a client, each fully separate.</p>

<p align="center">
  <a href="../../releases/latest"><b>⬇ Download the latest Alter.dmg</b></a>
</p>

---

## Why

Claude Desktop signs in to one account at a time. Alter gives each account its own data folder, so you can keep several open at once, each with its own login, chats, settings and connectors, and switch between them from one window.

## Features

- **One click per account.** Open an account, or jump to its window if it's already running.
- **Live status.** See at a glance which accounts are running.
- **Add accounts in seconds.** Pick a name and a color; sign in when it opens.
- **Fully separate.** Each account gets its own Claude Desktop data folder and its own Claude Code configuration (`CLAUDE_CONFIG_DIR`).
- **Safe by design.** Alter never deletes, moves or overwrites a folder. It refuses any name whose folders already exist, and it never touches your default Claude account.
- **Standalone.** Nothing to install besides Claude Desktop. Apple Silicon and Intel, macOS 13 or later.

## Install

1. Install [Claude Desktop](https://claude.ai/download) if you haven't already.
2. Download **Alter.dmg** from the [latest release](../../releases/latest), open it and drag **Alter** onto **Applications**.
3. Open Alter. The first time, macOS says it can't verify the developer, because the app isn't notarized yet. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only need to do this once.

## How it works

Each account is a separate Claude Desktop data folder. Alter opens Claude with:

```sh
open -n -a Claude --env CLAUDE_CONFIG_DIR=~/.claude-<name> --args --user-data-dir="$HOME/Library/Application Support/Claude-<Name>"
```

| What | Where |
|---|---|
| Account list | `~/Library/Application Support/Alter/accounts.json` |
| Claude Desktop data for an account | `~/Library/Application Support/Claude-<Name>` |
| Claude Code config for an account | `~/.claude-<name>` |

Each new account also gets a small policy file in `Claude-<Name>-3p/configLibrary` that turns off Claude's self-updater **for that account only**. Without it, an update would restart that copy of Claude signed in to your default account. Your main Claude keeps updating as normal.

Accounts made with [claude-multiprofile](https://www.npmjs.com/package/claude-multiprofile) are picked up automatically and opened through their own launchers.

**Removing an account:** quit it, delete its line from `accounts.json`, then delete its folders (`Claude-<Name>`, `Claude-<Name>-3p` and `~/.claude-<name>`) if you no longer need the data. Alter deliberately has no delete button.

## Build from source

You need Xcode or the Xcode Command Line Tools.

```sh
./build.sh            # builds build/Alter.app and dist/Alter.dmg
./build.sh install    # also installs it to ~/Applications
./selftest.sh         # checks name rules, running-instance detection and account creation (in a temporary home folder)
```

The whole app is one file, [`main.swift`](main.swift). The icon is drawn in code by [`icon.swift`](icon.swift).

## Contributing

Bug reports and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE)

---

<sub>Alter is an independent project. It is not made by, affiliated with, or endorsed by Anthropic. Claude is a trademark of Anthropic.</sub>
