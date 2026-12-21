# Contributing to Alter

Thanks for helping out! Bug reports, fixes and ideas are all welcome.

## Reporting a bug

[Open an issue](https://github.com/thePromisedKing/alter-for-claude/issues/new) and include:

- your macOS version and Mac type (Apple Silicon or Intel)
- your Claude Desktop version (**Claude → About Claude**)
- what you did, what you expected, and what happened instead

**Never paste the contents of a Claude data folder, `accounts.json`, or anything from `~/.claude-*`.** They can contain sign-in details. A description of the problem is enough.

## Suggesting a feature

Open an issue first and describe the problem it solves. Agreeing on an approach before you write code saves everyone time.

## Making a change

1. Fork the repo and create a branch off `main`.
2. Make your change.
3. Build it and run the self-test:

   ```sh
   ./build.sh install   # builds and installs Alter to ~/Applications
   ./selftest.sh        # must print OK twice
   ```

4. Open Alter and check your change works. Include a screenshot in the pull request if it changes how the app looks.
5. Open a pull request against `main` that explains what changed and why.

Only the maintainer can merge into `main`. They'll review your pull request and may ask for changes.

## Ground rules

These keep Alter small and safe to run on people's real data.

- **Never destroy data.** Alter must not delete, move or overwrite any existing folder or file it didn't just create. A new account must be refused if any of its folders already exist.
- **Never touch the default account.** `~/Library/Application Support/Claude` and `~/.claude` are read-only to Alter.
- **No dependencies.** Alter needs only macOS and Claude Desktop: no packages, frameworks or downloads at run time.
- **Keep it simple.** The app is one file, `main.swift`. Add code only for a real need, and prefer what macOS already provides.
- **Check it.** If you add or change logic (validation, account creation, running-instance detection), add a check to `selftest.swift`. The self-test must never write to the real home folder: creation tests run under a temporary `HOME`.
- **Keep the look consistent.** Reuse the existing `Card`, `Avatar` and `palette` helpers, and test in both light and dark mode.

## License

By contributing, you agree that your contributions are licensed under the [MIT License](LICENSE).
