// Renders a sound from sounds/index.html to a WAV file using headless Chrome.
// usage: node scripts/render-sound.mjs <sound-id> <out.wav>
import { spawn } from 'node:child_process';
import { mkdtempSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';

const [id = 'fm-bells', out = 'Resources/soft-landing.wav'] = process.argv.slice(2);
const page = 'file://' + resolve('sounds/index.html');
const port = 9300 + Math.floor(Math.random() * 500);
const chrome = spawn('/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', [
  '--headless=new', '--disable-gpu', `--remote-debugging-port=${port}`,
  `--user-data-dir=${mkdtempSync(join(tmpdir(), 'tik-chrome-'))}`, page,
], { stdio: 'ignore' });

const sleep = ms => new Promise(r => setTimeout(r, ms));
try {
  let target;
  for (let i = 0; i < 50 && !target; i++) {
    await sleep(200);
    try { target = (await (await fetch(`http://127.0.0.1:${port}/json`)).json()).find(t => t.type === 'page'); } catch {}
  }
  if (!target) throw new Error('Chrome did not start');
  const ws = new WebSocket(target.webSocketDebuggerUrl);
  await new Promise(r => (ws.onopen = r));
  const result = await new Promise(r => {
    ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id === 1) r(d.result); };
    ws.send(JSON.stringify({
      id: 1, method: 'Runtime.evaluate',
      params: {
        awaitPromise: true, returnByValue: true,
        expression: `(async () => {
          while (typeof SOUNDS === 'undefined') await new Promise(r => setTimeout(r, 50));
          const snd = SOUNDS.find(s => s.id === ${JSON.stringify(id)});
          const bytes = new Uint8Array(await encodeWav(await render(snd)).arrayBuffer());
          let bin = '';
          for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
          return btoa(bin);
        })()`,
      },
    }));
  });
  if (result.exceptionDetails) throw new Error(JSON.stringify(result.exceptionDetails));
  const buf = Buffer.from(result.result.value, 'base64');
  writeFileSync(out, buf);
  console.log(`wrote ${out} (${(buf.length / 1024).toFixed(0)} KB)`);
  ws.close();
} finally {
  chrome.kill();
}
