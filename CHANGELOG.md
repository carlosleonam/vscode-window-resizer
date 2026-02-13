# Changelog
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.0.3] - 2026-02-12
### Added
- Cross-editor compatibility: support running in VS Code forks (e.g. Google Antigravity) by passing the host app name (`vscode.env.appName`) to OS scripts.
- Windows: added `-AppHint` parameter to improve window detection for non-`Code.exe` processes / different window titles.
- macOS: AppleScript now supports a new calling convention with `appName` first, while remaining backward compatible.
- Linux: script now supports `appHint` first, and matches VS Code/Antigravity windows more flexibly.

### Changed
- Windows execution switched to named PowerShell parameters (`-AppHint -Width -Height -X -Y`) to avoid positional-argument binding issues.
- Build scripts now use `npx tsc` to ensure packaging/build works across shells/environments (avoids “tsc not recognized”).

### Fixed
- Linux: fixed a stray quote in the `wmctrl` command and improved error handling/messages.
- Clearer messaging around remote hosts (WSL/SSH): extension must run on UI side (`"extensionKind": ["ui"]`) to control the actual window.

## [0.0.2] - 2026-02-02
### Added
- Preset commands: **Resize Window: 1400×900** and **Resize & Center: 1400×900**.
- “Resize & Center: Choose Monitor…” picker on Windows, with multi-monitor awareness.
- Output channel **“Window Resizer”** with detailed logs.

### Changed
- Marked extension to run on UI side: `"extensionKind": ["ui"]` (prevents running in WSL/SSH where it can’t control the Windows window).
- Windows script now compiles C# via **`Add-Type -TypeDefinition`**; more reliable window detection and restore-before-resize.
- Renamed internal discriminator from `kind` → `variant` to avoid conflict with VS Code’s `QuickPickItem.kind`.

### Fixed
- “Nothing happens” cases when window was maximized/fullscreen or detection failed now show clear errors and auto-restore first.
- WSL install showing `wmctrl: command not found` clarified (Linux script is only for native Linux, not Remote-WSL).

## [0.0.1] - 2025-09-26
### Added
- Initial VS Code extension to **resize** and **center** the main window using OS-level tooling.
- Commands:
  - `Resize Window: Set Size…`
  - `Resize Window: 1280×720`
  - `Resize Window: 1400×900`
  - `Resize Window: 1920×1080`
  - `Resize & Center: Set Size…`
  - `Resize & Center: 1280×720`
  - `Resize & Center: 1400×900`
  - `Resize & Center: 1920×1080`
  - `Resize & Center: Choose Monitor…` (Windows)
- **Windows** implementation via PowerShell + Win32 (`EnumWindows`, `ShowWindow`, `SetWindowPos`).
- **Mac** implementation via `osascript` (AppleScript).
- **Linux (X11)** implementation via `wmctrl` (best-effort; Wayland may block).
- Output channel **“Window Resizer”** with logging for executed commands and errors.
- Multi-monitor support on Windows:
  - Monitor enumeration and quick pick (current / primary / by index).
  - Centering on selected monitor with working-area awareness.
- Preset **1400×900** (both standard and centered).

### Changed
- Switched PowerShell add-type usage from `-MemberDefinition` to **`-TypeDefinition`** to allow `using` directives and a full C# wrapper.
- Made window detection more robust: detects visible Electron windows and matches VS Code PIDs.
- VS Code extension metadata improvements:
  - Added `"extensionKind": ["ui"]` so the extension **runs on the UI (local) side**, avoiding WSL remote execution issues.
  - Added `repository`, `bugs`, `homepage` fields in `package.json`.
  - Added keywords.
- Build/tooling:
  - Removed deprecated `vscode` npm package; use `@types/vscode` for typings.
  - Pinned `vsce` to a valid version (`^2.15.0`).
  - Updated TypeScript config and scripts (`build`, `test`).
- UI/Types:
  - Resolved TypeScript conflict with `QuickPickItem.kind` by renaming our internal discriminator to `variant`.

### Fixed
- Handled case where nothing happened due to window not being found or being maximized/fullscreen; now we **restore** and **foreground** first.
- Clear error messages and logs when scripts fail (Windows/macOS/Linux).
- WSL issue: Linux script won’t control the Windows UI; documented and fixed by `"extensionKind": ["ui"]` and guidance to install locally.

### Docs/Repo
- Added `.gitignore` tailored for VS Code extensions and TypeScript builds.
- Added optional `.vscodeignore` to keep VSIX small.
- Added `README.md` and `LICENSE` (MIT).
- Added instructions for packaging (`vsce package`), installing from VSIX, and publishing.

[0.0.3]: https://github.com/carlosleonam/vscode-window-resizer/compare/v0.0.2...v0.0.3
[0.0.2]: https://github.com/carlosleonam/vscode-window-resizer/compare/v0.0.1...v0.0.2
[0.0.1]: https://github.com/carlosleonam/vscode-window-resizer/releases/tag/v0.0.1
