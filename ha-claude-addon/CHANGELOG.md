# Changelog

## [1.2.2] - 2026-12-24

### Changed
- Claude Code updated from 2.1.357 to 2.1.358.

## [1.2.1] - 2026-12-23

### Security
- The web terminal is now reachable only through Home Assistant. Previously other addons could connect to it directly on the internal network, without a login.
- The Supervisor token is no longer written to `/data/.mcp/config.json`; the old file is removed.

### Fixed
- Home Assistant is now really registered in Claude Code as the `homeassistant` MCP server. If you remove it with `claude mcp remove`, it stays removed.
- The watchdog stops after `max_death_tally` crashes in a row; before, the counter reset at the limit and it restarted forever.
- `scrollback_lines` now applies to the first window, and `theme: light` now works.
- Services are defined in the location that current s6-overlay expects, and start after setup is done.

## [1.2.0] - 2026-12-23

### Changed
- Claude Code updated from 2.1.228 to 2.1.357, which adds support for the latest Claude models. The version is now pinned in the Dockerfile (`CLAUDE_CODE_VERSION`).
- Base image updated from `hassio-addons/base` 15.0.1 to 22.0.0 (Alpine 3.25, Node.js 26).
- Added `ripgrep`, `libgcc` and `libstdc++`, used by Claude Code on Alpine.

### Fixed
- `claude-login.sh` works again: it uses `claude auth login` (`claude login` is no longer a command) and recognizes the new sign-in URL. The documentation is updated to match.

## [1.1.8] - 2026-08-12

### Fixed
- **No more re-login after restarts/updates**: `~/.claude.json` (login/account marker) is now symlinked to `/data/claude/.claude.json` so authentication state fully persists. Previously only the OAuth tokens survived, forcing a new login every restart.
- **Claude memory persists across restarts**: Claude now launches from a stable working directory (`/config` by default) instead of the s6 service directory, whose random path changed on every boot and made each session a brand-new "project" with empty memory/history.

### Added
- `working_dir` config option (default `/config`) — the directory Claude starts in.

## [1.1.2] - 2026-06-15

### Added
- `claude-login` command: wraps `claude login` and renders the OAuth URL as a QR code in the terminal — scan with your phone to bypass iframe clipboard restrictions

## [1.1.1] - 2026-06-15

### Fixed
- Removed fixed terminal width (no more horizontal scrollbar)
- `claude login` URL: press `c` to copy it — no need to click the wrapped link

## [1.1.0] - 2026-06-15

### Fixed
- tmux session persistence — browser tab switch no longer resets the terminal session
- s6-overlay v3 service registration (service was not starting after cont-init)
- Terminal width set to 220 columns so `claude login` URL fits on one line and is clickable
- Script permissions (Permission denied on cont-init scripts)
- Death count tracking moved to `/data/watchdog/` (persistent across restarts)

### Added
- Copy/paste shortcuts shown in terminal welcome message (`Ctrl+Shift+C` / `Ctrl+Shift+V`)

## [1.0.0] - 2026-06-14

### Added
- Initial release
- Claude Code CLI running inside Home Assistant via ttyd web terminal
- tmux session support for persistent terminal across browser refreshes
- Auth persistence via `/root/.claude → /data/claude/` symlink
- hass-mcp integration for structured HA entity/service access
- Watchdog with configurable max crash count
- Ingress panel in HA sidebar
- Multi-arch support: amd64 and aarch64
