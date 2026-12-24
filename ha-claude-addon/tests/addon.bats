#!/usr/bin/env bats
# Boots the built image next to a stand-in Supervisor and tests the running add-on.
# Usage: IMAGE=<add-on image> bats ha-claude-addon/tests/addon.bats
# Tests run in order and share one add-on container.

PREFIX="ha-claude-test"
ADDON="${PREFIX}-addon"
SUPERVISOR_IP="172.30.32.2" # the only address the add-on accepts
TOKEN="test-supervisor-token"

cleanup() {
    docker rm -f "${ADDON}" "${PREFIX}-supervisor" >/dev/null 2>&1 || true
    docker volume rm "${PREFIX}-data" >/dev/null 2>&1 || true
    docker network rm "${PREFIX}-net" >/dev/null 2>&1 || true
}

in_addon() {
    docker exec "${ADDON}" "$@"
}

# Retry a command for up to 30 seconds
eventually() {
    local i
    for i in $(seq 30); do
        "$@" && return 0
        sleep 1
    done
    echo "Timed out: $*" >&2
    return 1
}

http_status_from_supervisor() {
    docker exec "${PREFIX}-supervisor" curl -s -o /dev/null -w '%{http_code}' http://addon:7681/
}

terminal_is_up() {
    [ "$(http_status_from_supervisor)" = "200" ]
}

setup_file() {
    : "${IMAGE:?Set IMAGE to the add-on image to test}"
    cleanup
    docker network create --subnet 172.30.32.0/23 "${PREFIX}-net" >/dev/null

    # Data left by versions before 1.2.1
    docker run --rm -v "${PREFIX}-data:/data" --entrypoint sh "${IMAGE}" \
        -c "mkdir -p /data/.mcp && echo '${TOKEN}' > /data/.mcp/config.json"

    docker run -d --name "${PREFIX}-supervisor" \
        --network "${PREFIX}-net" --ip "${SUPERVISOR_IP}" --network-alias supervisor \
        -v "${BATS_TEST_DIRNAME}/helpers:/helpers:ro" -e TEST_TOKEN="${TOKEN}" \
        -e OPTIONS='{"watchdog_enabled":true,"auto_start_claude":true,"font_size":17,"theme":"light","tmux_enabled":true,"scrollback_lines":12345,"max_death_tally":3,"working_dir":"/config"}' \
        --entrypoint node "${IMAGE}" /helpers/supervisor.js >/dev/null

    docker run -d --name "${ADDON}" \
        --network "${PREFIX}-net" --network-alias addon \
        -v "${PREFIX}-data:/data" --tmpfs /config \
        -e SUPERVISOR_TOKEN="${TOKEN}" "${IMAGE}" >/dev/null

    if ! eventually terminal_is_up; then
        docker logs "${ADDON}" >&2
        return 1
    fi
}

teardown_file() {
    cleanup
}

@test "Claude Code is the version pinned in the Dockerfile" {
    pinned=$(sed -n 's/^ARG CLAUDE_CODE_VERSION=//p' "${BATS_TEST_DIRNAME}/../Dockerfile")
    run in_addon claude --version
    echo "${output}"
    [ "${status}" -eq 0 ]
    [[ "${output}" == "${pinned} "* ]]
}

@test "login and settings are stored on /data" {
    [ "$(in_addon readlink /root/.claude)" = "/data/claude" ]
}

@test "the token file left by old versions is removed" {
    run in_addon test -e /data/.mcp
    [ "${status}" -eq 1 ]
}

@test "other containers cannot reach the terminal" {
    run docker run --rm --network "${PREFIX}-net" --entrypoint curl "${IMAGE}" \
        -s -o /dev/null -w '%{http_code}' http://addon:7681/
    echo "${output}"
    [ "${output}" = "403" ]
}

@test "the terminal opens through the Supervisor with the configured look" {
    run docker exec "${PREFIX}-supervisor" node /helpers/terminal.js
    tr -cd '[:print:]' <<< "${output}" | head -c 1000
    [ "${status}" -eq 0 ]
    [[ "${output}" == *'"fontSize": 17'* || "${output}" == *'"fontSize":17'* ]]
    [[ "${output}" == *'#ffffff'* ]]
    in_addon tmux has-session -t claude-code
}

@test "scrollback_lines applies to the first window" {
    [ "$(in_addon tmux display -p -t claude-code '#{history_limit}')" = "12345" ]
}

@test "Claude starts in working_dir, so its memory is found again" {
    [ "$(in_addon tmux display -p -t claude-code '#{pane_current_path}')" = "/config" ]
}

@test "Home Assistant is registered in Claude Code" {
    eventually in_addon test -e /data/.hass-mcp-registered
    run in_addon jq -r '.mcpServers.homeassistant.command' /data/claude/.claude.json
    echo "${output}"
    [ "${output}" = "/usr/bin/hass-mcp-supervisor" ]
    [ "$(in_addon readlink /root/.claude.json)" = "/data/claude/.claude.json" ]
}

@test "the MCP server reads states from Home Assistant" {
    run docker exec -i "${ADDON}" bash -c '(cat; sleep 5) | timeout 10 hass-mcp-supervisor' <<'JSON'
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"ha_list_states","arguments":{}}}
JSON
    echo "${output}"
    [[ "${output}" == *"light.test"* ]]
}

@test "the Supervisor token is not written to disk" {
    run in_addon grep -rl "${TOKEN}" /data /root /config
    echo "${output}"
    [ "${status}" -eq 1 ]
}

@test "claude-login.sh shows a sign-in link" {
    run docker exec "${ADDON}" timeout 20 claude-login.sh
    echo "${output}"
    [[ "${output}" == *"Click here to sign in"* ]]
}

@test "the watchdog restarts the terminal, then gives up after max_death_tally crashes" {
    for crash in 1 2; do
        in_addon pkill -9 -x ttyd
        eventually terminal_is_up
    done
    in_addon pkill -9 -x ttyd
    sleep 5
    run in_addon pgrep -x ttyd
    [ "${status}" -eq 1 ]
    docker logs "${ADDON}" 2>&1 | grep "crashed 3 times in a row, giving up"
}
