# multi-claude-desktop
Use two or more Claude accounts side by side on one Windows PC. Each account gets its own Claude Desktop window, its own shortcut and, if you want, its own Claude Code terminal command.

Türkçe: [README.tr.md](README.tr.md)

> Unofficial project, not affiliated with or endorsed by Anthropic. "Claude" is a trademark of Anthropic.

## Install
You need Windows 11 and the current (MSIX) version of [Claude Desktop](https://claude.com/download), opened at least once. The older `.exe` installation is not supported.

1. [Download the ZIP](https://github.com/kalkanozgur/multi-claude-desktop/archive/refs/heads/main.zip) and extract it.
2. Double-click **`install.cmd`**.
3. Name your accounts and press **Install**. Any name works: a code (`work`), a user name or a nickname.
4. Say **Yes** to open the new accounts, then sign in once in each window.

No administrator rights needed. If Windows shows a "protected your PC" warning, choose **More info → Run anyway**. The scripts are short, so you can read them first.

**Signing in:** continue with e-mail and type the code you receive. Browser sign-in (Google, SSO) may return to the other Claude window, because Windows links `claude://` to only one of them.

## What you get
For an account named `work`:

| What | Where |
|---|---|
| Shortcut **Claude (work)** | Desktop and Start menu |
| Desktop profile (sign-in, app data) | `%LOCALAPPDATA%\Packages\Claude_pzs8sxrjxfjjc\LocalCache\Roaming\Claude-profile-work` |
| Terminal command `claude-work` (optional) | `%LOCALAPPDATA%\Microsoft\WindowsApps\claude-work.cmd` |
| Claude Code settings for that command | `%USERPROFILE%\.claude-work` |

- The account already open in Claude keeps its normal profile. If you name it too, it gets a shortcut and a command like the others.
- `claude-work` needs [Claude Code](https://claude.com/claude-code). The first run asks you to sign in.
- To add an account later, run `install.cmd` again. Existing shortcuts and commands are never overwritten.

## Good to know
- **The Code tab is shared.** The Code tab of every desktop window uses the same `%USERPROFILE%\.claude` folder, so memory and session history are not separated by account. The terminal commands are separated.
- **Uninstalling or resetting Claude Desktop can delete the extra profiles.** You then have to sign in again.
- Shortcuts do not contain a version number, so they should keep working after Claude updates.

## Uninstall
Close the account's window, then delete the items in the table above for that account, and `%LOCALAPPDATA%\multi-claude-desktop` (the shortcut icon).

## Development
Works with Windows PowerShell 5.1 and PowerShell 7. The test uses a temporary folder and prints `OK`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File software\tests\install.test.ps1
```

## License
[MIT](LICENSE)
