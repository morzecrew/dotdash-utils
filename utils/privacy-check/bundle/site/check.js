// The page's check. It asks v4.<name>/where and v6.<name>/where for the
// address each request came from, with no query, no body and no credentials,
// and compares their estimated timezones with this browser's. Nothing it
// reads in the browser is sent anywhere.
'use strict';

(() => {
  const $ = (id) => document.getElementById(id);
  const zone = Intl.DateTimeFormat().resolvedOptions().timeZone;

  // A zone's UTC offset at an instant as Intl names it, "GMT+01:00", or "GMT"
  // at zero. Throws for a zone this browser does not know.
  const formats = new Map();
  function offset(tz, t) {
    let f = formats.get(tz);
    if (!f) {
      f = new Intl.DateTimeFormat('en-US', {timeZone: tz, timeZoneName: 'longOffset'});
      formats.set(tz, f);
    }
    return f.formatToParts(t).find((p) => p.type === 'timeZoneName').value;
  }
  const utc = (o) => o.replace(/^GMT/, 'UTC');

  // dotdash's comparison: same clock when two zones give the same UTC offset
  // now and at every hour of the next 365 days, same now when they agree now
  // alone, different otherwise, unknown without either.
  function clock(a, b, now) {
    if (!a || !b) return 'unknown';
    try {
      if (offset(a, now) !== offset(b, now)) return 'different';
      for (let h = 1; h <= 365 * 24; h++) {
        const t = now + h * 3600000;
        if (offset(a, t) !== offset(b, t)) return 'same now';
      }
      return 'same clock';
    } catch {
      return 'unknown';
    }
  }

  const said = {
    'same clock': 'Same clock: this browser keeps the same time as the address, all year.',
    'same now': 'Same now: they agree today, but not all year; their daylight saving differs.',
    different: 'Different: a site can tell this browser does not keep the address\'s time.',
    unknown: 'Unknown: there is no timezone to compare.',
  };

  const notes = $('notes');
  function note(text) {
    const li = document.createElement('li');
    li.textContent = text;
    notes.append(li);
  }

  function show(id, value, cls) {
    const el = $(id);
    el.textContent = value;
    if (cls) el.className = cls;
  }

  // GET /where on one family's name. A family that does not answer is not
  // observed, which says nothing of whether it is absent.
  async function where(family) {
    const r = await fetch(`https://v${family}.${location.hostname}/where`, {
      cache: 'no-store',
      credentials: 'omit',
      referrerPolicy: 'no-referrer',
      signal: AbortSignal.timeout(10000),
    });
    if (!r.ok) throw new Error(`v${family}.${location.hostname} answered ${r.status}`);
    const a = await r.json();
    if (a.where !== 1) throw new Error(`v${family}.${location.hostname} gave an answer this page does not read`);
    if (a.family !== family) {
      throw new Error(`v${family}.${location.hostname} was reached over IPv${a.family}: its DNS holds more than one family`);
    }
    return a;
  }

  function family(f, a, now) {
    const p = `v${f}-`;
    show(`${p}address`, a.address);
    const e = a.estimated;
    if (!e) {
      for (const k of ['country', 'region', 'city', 'timezone']) show(p + k, '—');
      show(`${p}source`, 'no estimate: the lookup has no database yet');
      show(`${p}clock`, said.unknown, 'unknown');
      return null;
    }
    for (const k of ['country', 'region', 'city', 'timezone']) show(p + k, e[k] ?? 'unknown');
    show(`${p}source`, e.source);
    const c = clock(zone, e.timezone, now);
    show(`${p}clock`, said[c], c.replace(' ', '-'));
    return e.timezone;
  }

  function notObserved(f, err) {
    const p = `v${f}-`;
    show(`${p}address`, 'not observed', 'unknown');
    for (const k of ['country', 'region', 'city', 'timezone', 'source', 'clock']) show(p + k, '—');
    note(`IPv${f} not observed: no answer from v${f}.${location.hostname} (${err.message}). ` +
      `This browser, its network or its exit may have no IPv${f} route, something may have stopped the request, ` +
      `or this page's machine may have no IPv${f} address for that name. It is not proof that the family is absent.`);
  }

  async function run() {
    const now = Date.now();
    show('browser-timezone', zone || 'unknown');
    try {
      show('browser-offset', utc(offset(zone, now)));
    } catch {
      show('browser-offset', 'unknown');
    }
    show('browser-languages', navigator.languages?.join(', ') || navigator.language || 'none');

    try {
      const s = await navigator.permissions.query({name: 'geolocation'});
      show('geolocation', {granted: 'granted: a site may read the position without asking',
        prompt: 'prompt: a site that asks makes the browser ask you',
        denied: 'denied: a site that asks gets nothing'}[s.state] || s.state);
    } catch {
      show('geolocation', 'unknown: this browser does not say');
    }

    const [v4, v6] = await Promise.allSettled([where(4), where(6)]);
    const zones = {};
    let language = null;
    for (const [f, r] of [[4, v4], [6, v6]]) {
      if (r.status === 'fulfilled') {
        zones[f] = family(f, r.value, now);
        language ??= r.value.accept_language;
      } else {
        notObserved(f, r.reason);
      }
    }
    show('accept-language', language === null ? 'not observed' : language || 'none sent');

    if (zones[4] && zones[6] && clock(zones[4], zones[6], now) !== 'same clock') {
      const m = $('mixed');
      m.textContent = 'Mixed: the IPv4 and IPv6 addresses do not keep the same clock, ' +
        'so a site that sees both can tell they seem to be in different places.';
      m.hidden = false;
    }
  }

  // Local candidates only, after the user asks: no STUN or TURN server, so
  // gathering sends nothing out.
  async function webrtc() {
    const list = $('candidates');
    list.textContent = '';
    const add = (text) => {
      const li = document.createElement('li');
      li.textContent = text;
      list.append(li);
    };
    if (typeof RTCPeerConnection !== 'function') {
      add('This browser has no WebRTC, so a page can learn nothing through it.');
      return;
    }
    const pc = new RTCPeerConnection({iceServers: []});
    const seen = new Set();
    const done = new Promise((resolve) => {
      pc.addEventListener('icecandidate', (e) => {
        if (!e.candidate) return resolve();
        const address = e.candidate.address || e.candidate.candidate.split(' ')[4];
        if (address) seen.add(address);
      });
      setTimeout(resolve, 5000);
    });
    pc.createDataChannel('check');
    await pc.setLocalDescription(await pc.createOffer());
    await done;
    pc.close();
    if (seen.size === 0) {
      add('No local candidate: WebRTC gave this page no address.');
      return;
    }
    for (const a of seen) {
      add(a.endsWith('.local')
        ? `${a}: a random name the browser makes up, which hides the local address`
        : `${a}: a local address any page can read this way`);
    }
  }

  $('webrtc').addEventListener('click', () => {
    webrtc().catch((err) => {
      $('candidates').textContent = `WebRTC failed: ${err.message}`;
    });
  });
  run();
})();
