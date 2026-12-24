// Opens the web terminal like a browser does and prints what it receives.
const ws = new WebSocket('ws://addon:7681/ws', ['tty']);
ws.binaryType = 'arraybuffer';
ws.onopen = () => ws.send(new TextEncoder().encode(JSON.stringify({ AuthToken: '', columns: 120, rows: 40 })));
ws.onmessage = (event) => process.stdout.write(Buffer.from(event.data));
ws.onerror = () => { console.log('connection refused'); process.exit(1); };
setTimeout(() => process.exit(0), 8000);
