#!/usr/bin/with-contenv bashio

# TASK-004: Setup directory structure, symlinks, and log versions for HA Claude Addon

bashio::log.info "Starting addon setup..."

# Ensure persistent storage directory exists
mkdir -p /data/claude

# Ensure /root/.claude is always a symlink to /data/claude
# If it's a real directory (e.g. from a previous bad state), migrate its contents first
if [ -d "/root/.claude" ] && [ ! -L "/root/.claude" ]; then
    bashio::log.warning "/root/.claude is a real directory, migrating contents to /data/claude..."
    cp -a /root/.claude/. /data/claude/ 2>/dev/null || true
    rm -rf /root/.claude
fi

# Remove broken symlink if present
if [ -L "/root/.claude" ] && [ ! -e "/root/.claude" ]; then
    bashio::log.warning "Removing broken symlink /root/.claude"
    rm -f /root/.claude
fi

# Create symlink if not already correct
if [ ! -L "/root/.claude" ]; then
    bashio::log.info "Creating symlink /root/.claude -> /data/claude"
    ln -s /data/claude /root/.claude
fi

# Log version information for debugging and monitoring
bashio::log.info "=== Version Information ==="
bashio::log.info "Node.js: $(node --version 2>/dev/null || echo 'not installed')"
bashio::log.info "ttyd: $(ttyd --version 2>/dev/null || echo 'not installed')"
bashio::log.info "claude-code: $(claude --version 2>/dev/null || echo 'not installed')"
bashio::log.info "=== End Version Information ==="

# Verify symlink is working correctly
if [ -L "/root/.claude" ]; then
    bashio::log.info "Symlink /root/.claude -> /data/claude verified successfully"
else
    bashio::log.warning "WARNING: Symlink /root/.claude not found or broken!"
fi

# Versions before 1.2.1 wrote the Supervisor token to a file that nothing read
rm -f /data/.mcp/config.json
rmdir /data/.mcp 2>/dev/null || true

bashio::log.info "Setup completed successfully"
