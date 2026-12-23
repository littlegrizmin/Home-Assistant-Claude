#!/usr/bin/with-contenv bashio

AUTO_START=$(bashio::config 'auto_start_claude')
WORKING_DIR=$(bashio::config 'working_dir')
WORKING_DIR=${WORKING_DIR:-/config}

echo ""
echo "╔══════════════════════════════════════╗"
echo "║       Claude Code — Home Assistant   ║"
echo "╠══════════════════════════════════════╣"
echo "║  Copy: Ctrl+Shift+C  (or select)     ║"
echo "║  Paste: Ctrl+Shift+V (or right-click)║"
echo "║  First login: run claude-login.sh    ║"
echo "╚══════════════════════════════════════╝"
echo ""

# Persist ~/.claude.json (login/account marker) on /data so re-login is not
# required after restarts/updates. The OAuth tokens already live in
# /data/claude (via the /root/.claude symlink), but .claude.json is a separate
# file on the ephemeral overlay — symlink it to /data too. Idempotent.
mkdir -p /data/claude
if [ ! -L /root/.claude.json ]; then
    if [ -e /data/claude/.claude.json ]; then
        rm -f /root/.claude.json
    elif [ -f /root/.claude.json ]; then
        mv /root/.claude.json /data/claude/.claude.json
    fi
    ln -sf /data/claude/.claude.json /root/.claude.json
fi

# Launch from a stable working directory — Claude Code keys its per-project
# memory/history off the cwd, and the s6 service dir changes on every boot.
cd "${WORKING_DIR}" 2>/dev/null || cd /config 2>/dev/null || cd /data

if ! command -v claude &>/dev/null; then
    echo "ERROR: 'claude' not found in PATH"
    exec bash -l
fi

# Register Home Assistant as an MCP server once; if the user removes it later,
# the marker keeps it removed.
if [ ! -e /data/.hass-mcp-registered ] && command -v hass-mcp &>/dev/null; then
    if MCP_RESULT=$(claude mcp add --scope user homeassistant -- /usr/bin/hass-mcp-supervisor 2>&1) \
        || [[ "${MCP_RESULT}" == *"already exists"* ]]; then
        touch /data/.hass-mcp-registered
    else
        echo "Could not register the Home Assistant MCP server: ${MCP_RESULT}"
    fi
fi

if [ ! -f "/root/.claude/auth.json" ] && [ ! -f "/root/.claude/.credentials.json" ]; then
    echo "Not authenticated. Run: claude auth login"
    echo ""
fi

if [ "${AUTO_START}" = "true" ]; then
    exec env TERM=xterm-256color claude
else
    echo "Type 'claude' to start a session."
    exec bash -l
fi
