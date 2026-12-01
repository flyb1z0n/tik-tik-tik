// Shared mock harness: timer state, fake menu bar, minimize-to-tray, keyboard shortcuts.
// Each design calls Tik.mount({ render(s), tray(s) }) and marks clickable elements with
// data-preset="15" or data-action="toggle|reset|minimize|next:1".
(() => {
  const PRESETS = [5, 10, 15, 30, 45, 50, 60];
  const q = new URLSearchParams(location.search);
  const pad = n => String(n).padStart(2, '0');

  const s = {
    presets: PRESETS,
    minutes: 15, total: 900, remaining: 900,
    running: false, done: false, minimized: false,
    speed: Number(q.get('speed')) || 1,
    fmt(sec) { sec = Math.max(0, Math.ceil(sec)); return pad(Math.floor(sec / 60)) + ':' + pad(sec % 60); },
  };
  Object.defineProperties(s, {
    progress: { get: () => (s.total ? 1 - s.remaining / s.total : 0) },
    left: { get: () => (s.total ? s.remaining / s.total : 1) },
    paused: { get: () => !s.running && !s.done && s.remaining < s.total },
    active: { get: () => s.running || s.paused || s.done },
    time: { get: () => s.fmt(s.remaining) },
    state: { get: () => (s.done ? 'done' : s.running ? 'running' : s.paused ? 'paused' : 'idle') },
  });

  let ac;
  const audio = () => {
    ac ||= new (window.AudioContext || window.webkitAudioContext)();
    if (ac.state === 'suspended') ac.resume();
    return ac;
  };
  // Alarm: the "Soft Landing" FM bells from sounds/index.html, looped until dismissed.
  const mtof = m => 440 * 2 ** ((m - 69) / 12);
  const NOTES = { D5: 74, E5: 76, G5: 79, A5: 81, C6: 84, A3: 57, C4: 60 };
  function bell(c, out, f, t, v, d, ratio = 3.5) {
    const car = c.createOscillator(), mod = c.createOscillator(), mg = c.createGain(), g = c.createGain();
    car.frequency.value = f; mod.frequency.value = f * ratio;
    mg.gain.setValueAtTime(f * 2.2, t); mg.gain.exponentialRampToValueAtTime(f * .04, t + d);
    mod.connect(mg).connect(car.frequency);
    g.gain.setValueAtTime(.0001, t); g.gain.linearRampToValueAtTime(v, t + .003); g.gain.exponentialRampToValueAtTime(.0001, t + d);
    car.connect(g).connect(out);
    car.start(t); mod.start(t); car.stop(t + d + .05); mod.stop(t + d + .05);
  }
  function softLanding(c, out, t) {
    const seq = [['E5', 0], ['G5', .3], ['A5', .6], ['C6', .9], ['A5', 1.5], ['G5', 1.8], ['E5', 2.1], ['D5', 2.7], ['E5', 3.0], ['G5', 3.3], ['E5', 3.6]];
    seq.forEach(([n, d], i) => { const last = i === seq.length - 1; bell(c, out, mtof(NOTES[n]), t + d, last ? .14 : .1, last ? 2.4 : 1.6); });
    bell(c, out, mtof(NOTES.A3), t, .06, 3, 1); bell(c, out, mtof(NOTES.C4), t + 2.1, .06, 3, 1);
  }
  let alarmBus, alarmTimer;
  function startAlarm() {
    const c = audio();
    alarmBus = c.createGain(); alarmBus.gain.value = 1.6;
    const d = c.createDelay(2), fb = c.createGain(), wet = c.createGain(), lp = c.createBiquadFilter();
    d.delayTime.value = .42; fb.gain.value = .38; wet.gain.value = .35; lp.type = 'lowpass'; lp.frequency.value = 3000;
    const inp = c.createGain();
    inp.connect(alarmBus); inp.connect(d); d.connect(lp); lp.connect(fb); fb.connect(d); lp.connect(wet); wet.connect(alarmBus);
    alarmBus.connect(c.destination);
    const loop = () => { softLanding(c, inp, c.currentTime + .05); alarmTimer = setTimeout(loop, 6000); };
    loop();
  }
  function stopAlarm() {
    clearTimeout(alarmTimer);
    if (!alarmBus) return;
    const b = alarmBus; alarmBus = null;
    b.gain.setTargetAtTime(0, ac.currentTime, .05);
    setTimeout(() => b.disconnect(), 500);
  }

  let win, trayEl, cfg;
  function aim() {
    const w = win.getBoundingClientRect(), t = trayEl.getBoundingClientRect();
    win.style.setProperty('--tx', (t.left + t.width / 2 - (w.left + w.width / 2)) + 'px');
    win.style.setProperty('--ty', (t.top + t.height / 2 - (w.top + w.height / 2)) + 'px');
  }

  const setMinutes = m => { s.minutes = m; s.total = m * 60; s.remaining = s.total; s.done = false; };
  const A = {
    preset(m) { setMinutes(+m); s.running = true; audio(); },
    select(m) { setMinutes(+m); s.running = false; },
    next(d) {
      const i = PRESETS.indexOf(s.minutes);
      A.select(PRESETS[(i + Number(d) + PRESETS.length) % PRESETS.length]);
    },
    toggle() { audio(); s.running = !s.running; },
    reset() { s.running = false; s.done = false; s.remaining = s.total; },
    minimize() { if (!s.minimized) { aim(); s.minimized = true; } },
    tray() { s.minimized ? (s.minimized = false) : A.minimize(); },
  };
  // While the alarm rings, any input dismisses it first; a preset also starts a new timer.
  function act(name, arg) {
    if (s.done) {
      stopAlarm(); A.reset();
      if (name === 'preset') A.preset(arg);
      if (name === 'tray') s.minimized = false;
      return;
    }
    A[name]?.(arg);
  }

  document.addEventListener('click', e => {
    const el = e.target.closest('[data-preset],[data-action]');
    if (!el) return;
    if (el.dataset.preset) act('preset', el.dataset.preset);
    else { const [name, arg] = el.dataset.action.split(':'); act(name, arg); }
    render();
  });
  document.addEventListener('keydown', e => {
    if (s.done && !e.metaKey) { e.preventDefault(); act('dismiss'); render(); return; }
    if (e.key >= '1' && e.key <= '7') act('preset', PRESETS[e.key - 1]);
    else if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); act('toggle'); }
    else if (e.key === 'r') act('reset');
    else if (e.key === 'm' || e.key === 'Escape') act('tray');
    else if (e.key === 'ArrowLeft' || e.key === 'ArrowUp') act('next', -1);
    else if (e.key === 'ArrowRight' || e.key === 'ArrowDown') act('next', 1);
    else return;
    render();
  });
  window.addEventListener('message', e => { if (e.data && e.data.speed) s.speed = e.data.speed; });

  let last = performance.now();
  setInterval(() => {
    const now = performance.now(), dt = (now - last) / 1000;
    last = now;
    if (s.running) {
      s.remaining -= dt * s.speed;
      if (s.remaining <= 0) { s.remaining = 0; s.running = false; s.done = true; startAlarm(); }
    }
    render();
  }, 50);

  let lastTray = '', minNote;
  function clock() {
    const d = new Date();
    return d.toLocaleDateString('en-US', { weekday: 'short' }) + ' ' +
      d.toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
  }
  function render() {
    if (!cfg) return;
    cfg.render(s);
    const t = cfg.tray(s);
    if (t !== lastTray) { trayEl.innerHTML = t; lastTray = t; }
    trayEl.dataset.state = s.state;
    document.body.dataset.state = s.state;
    win.classList.toggle('min', s.minimized);
    minNote.style.display = s.minimized ? '' : 'none';
    document.getElementById('mb-clock').textContent = clock();
  }

  const wifi = '<svg width="16" height="12" viewBox="0 0 16 12"><path fill="#fff" d="M8 11.5 5.6 9a3.4 3.4 0 0 1 4.8 0zM3.4 6.8a6.5 6.5 0 0 1 9.2 0l-1.1 1.1a5 5 0 0 0-7 0zM1.2 4.6a9.6 9.6 0 0 1 13.6 0l-1.1 1.1a8 8 0 0 0-11.4 0z"/></svg>';
  const batt = '<svg width="24" height="12" viewBox="0 0 24 12"><rect x=".5" y=".5" width="20" height="11" rx="3" fill="none" stroke="#fff" opacity=".5"/><rect x="2" y="2" width="14" height="8" rx="1.5" fill="#fff"/><rect x="21.5" y="4" width="1.5" height="4" rx=".7" fill="#fff" opacity=".5"/></svg>';

  window.Tik = {
    s, A,
    mount(c) {
      cfg = c;
      win = document.getElementById('win');
      const mb = document.createElement('div');
      mb.className = 'mb';
      mb.innerHTML = `<div class="mb-l"><span class="apple">\uF8FF</span><b>tik-tik-tik</b><span>File</span><span>Edit</span><span>Window</span></div>
        <div class="mb-r"><div class="tray" id="tray" data-action="tray" title="click to show / hide window"></div>${batt}${wifi}<span id="mb-clock"></span></div>`;
      document.body.prepend(mb);
      trayEl = document.getElementById('tray');
      const hint = document.createElement('div');
      hint.className = 'hint';
      hint.textContent = '1–7 presets · space start/pause · r reset · m hide · any key stops alarm';
      minNote = document.createElement('div');
      minNote.className = 'hint min-note';
      minNote.textContent = '↑ minimized: click the menu-bar item to bring the window back';
      document.body.append(hint, minNote);
      if (q.get('start')) {
        setMinutes(+q.get('start'));
        s.remaining = s.total * (Number(q.get('left')) || 1);
        s.running = true;
      }
      render();
    },
  };
  window.$ = id => document.getElementById(id);
})();
