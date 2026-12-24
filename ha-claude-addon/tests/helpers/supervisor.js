// Stand-in for the Home Assistant Supervisor: answers the add-on's API calls
// and proxies a one-entity Home Assistant over WebSocket.
const http = require('http');
const crypto = require('crypto');

const TOKEN = process.env.TEST_TOKEN;
const options = JSON.parse(process.env.OPTIONS);
const info = {
  name: 'Claude Code', version: '0.0.0', version_latest: '0.0.0', options,
  arch: 'amd64', machine: 'test', hostname: 'test', operating_system: 'test',
  homeassistant: '2026.12.3', supervisor: '2026.12.4', channel: 'stable',
  supported: true, healthy: true, state: 'running',
};

const server = http.createServer((req, res) => {
  res.setHeader('content-type', 'application/json');
  res.end(JSON.stringify({ result: 'ok', data: req.url.includes('options/config') ? options : info }));
});

// Minimal WebSocket server, to avoid a dependency
server.on('upgrade', (req, socket) => {
  const accept = crypto.createHash('sha1')
    .update(req.headers['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
  socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n'
    + `Sec-WebSocket-Accept: ${accept}\r\n\r\n`);
  socket.on('error', () => {});

  const send = (message) => {
    const body = Buffer.from(JSON.stringify(message));
    const header = body.length < 126 ? [0x81, body.length] : [0x81, 126, body.length >> 8, body.length & 255];
    socket.write(Buffer.concat([Buffer.from(header), body]));
  };
  const answer = (message) => {
    if (message.type === 'auth') {
      send({ type: message.access_token === TOKEN ? 'auth_ok' : 'auth_invalid', ha_version: info.homeassistant });
    } else {
      const states = [{ entity_id: 'light.test', state: 'on', attributes: {}, context: {} }];
      send({ id: message.id, type: 'result', success: true, result: message.type === 'get_states' ? states : null });
    }
  };

  send({ type: 'auth_required', ha_version: info.homeassistant });
  let buffer = Buffer.alloc(0);
  socket.on('data', (chunk) => {
    buffer = Buffer.concat([buffer, chunk]);
    while (buffer.length >= 2) {
      let length = buffer[1] & 127;
      let offset = 2;
      if (length === 126) {
        if (buffer.length < 4) return;
        length = buffer.readUInt16BE(2);
        offset = 4;
      }
      if (buffer.length < offset + 4 + length) return;
      const mask = buffer.subarray(offset, offset + 4);
      const body = Buffer.from(buffer.subarray(offset + 4, offset + 4 + length)).map((v, i) => v ^ mask[i % 4]);
      const opcode = buffer[0] & 15;
      buffer = buffer.subarray(offset + 4 + length);
      if (opcode === 1) [].concat(JSON.parse(Buffer.from(body).toString())).forEach(answer);
    }
  });
});

server.listen(80);
