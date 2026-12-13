// The page as a browser runs it: served with the CSP the bundle's Caddyfile
// sets, /where answered from fixtures with its CORS header, and every other
// request refused and recorded. The browser is set to Europe/Berlin and de-DE
// (playwright.config.js).
import {readFileSync} from 'node:fs';
import {expect, test} from '@playwright/test';

const name = 'check.example.com';
const site = new URL('../bundle/site/', import.meta.url);
const caddyfile = readFileSync(new URL('../bundle/templates/Caddyfile.tmpl', import.meta.url), 'utf8')
  .replaceAll('{{ $name }}', name);
const csp = caddyfile.match(/Content-Security-Policy "([^"]+)"/)[1];
const origin = caddyfile.match(/Access-Control-Allow-Origin (\S+)/)[1];
const types = {html: 'text/html; charset=utf-8', js: 'text/javascript', css: 'text/css'};
const january = new Date('2026-01-15T12:00:00Z');
const july = new Date('2026-07-15T12:00:00Z');

const answer = (family, address, estimated) =>
  ({where: 1, address, family, accept_language: 'de-DE,de;q=0.9', estimated});
const estimate = (timezone) =>
  ({country: 'XA', region: 'West Region', city: 'Alpha', timezone, source: 'DB-IP Lite 2026-12'});

// open(page, {4: answer, 6: answer}, now): loads the page; a family with no
// answer is unreachable. Returns every request the browser made, as it made it.
async function open(page, answers, now) {
  const requests = [];
  await page.addInitScript(() => {
    window.peerConnections = [];
    const Peer = window.RTCPeerConnection;
    if (Peer) {
      window.RTCPeerConnection = function (config) {
        window.peerConnections.push(JSON.stringify(config));
        return new Peer(config);
      };
    }
    window.positionsAsked = 0;
    for (const k of ['getCurrentPosition', 'watchPosition']) {
      navigator.geolocation[k] = () => window.positionsAsked++;
    }
  });
  await page.context().route('**/*', async (route) => {
    const req = route.request();
    const url = new URL(req.url());
    requests.push({method: req.method(), url, body: req.postData()});
    if (url.hostname === name) {
      const file = url.pathname === '/' ? 'index.html' : url.pathname.slice(1);
      let body;
      try {
        body = readFileSync(new URL(file, site));
      } catch {
        return route.fulfill({status: 404, body: ''});
      }
      return route.fulfill({
        body,
        contentType: types[file.split('.').pop()],
        headers: {'Content-Security-Policy': csp, 'Referrer-Policy': 'no-referrer'},
      });
    }
    const family = url.hostname.match(/^v([46])\.check\.example\.com$/)?.[1];
    if (family && url.pathname === '/where' && answers[family]) {
      return route.fulfill({json: answers[family], headers: {'Access-Control-Allow-Origin': origin, 'Cache-Control': 'no-store'}});
    }
    return route.abort(family ? 'addressunreachable' : 'blockedbyclient');
  });
  if (now) await page.clock.setFixedTime(now);
  await page.goto(`https://${name}/`);
  return requests;
}

test('both families on the browser\'s clock: same clock, nothing mixed', async ({page}) => {
  await open(page, {
    4: answer(4, '203.0.113.42', estimate('Europe/Zurich')),
    6: answer(6, '2001:db8:a::42', estimate('Europe/Berlin')),
  }, january);
  await expect(page.locator('#v4-clock')).toHaveText(/^Same clock/);
  await expect(page.locator('#v6-clock')).toHaveText(/^Same clock/);
  await expect(page.locator('#v4-address')).toHaveText('203.0.113.42');
  await expect(page.locator('#v6-address')).toHaveText('2001:db8:a::42');
  await expect(page.locator('#v4-timezone')).toHaveText('Europe/Zurich');
  await expect(page.locator('#v4-source')).toHaveText('DB-IP Lite 2026-12');
  await expect(page.locator('#mixed')).toBeHidden();
  await expect(page.locator('#browser-timezone')).toHaveText('Europe/Berlin');
  await expect(page.locator('#browser-offset')).toHaveText('UTC+01:00');
  await expect(page.locator('#browser-languages')).toContainText('de-DE');
  await expect(page.locator('#accept-language')).toHaveText('de-DE,de;q=0.9');
  await expect(page.locator('#geolocation')).toHaveText(/^prompt/);
  await expect(page.locator('footer a[href="https://db-ip.com"]')).toHaveText(/IP Geolocation by\s+DB-IP/);
});

test('a family on another clock: different, and the two mixed', async ({page}) => {
  await open(page, {
    4: answer(4, '203.0.113.42', estimate('America/New_York')),
    6: answer(6, '2001:db8:a::42', estimate('Europe/Berlin')),
  });
  await expect(page.locator('#v4-clock')).toHaveText(/^Different/);
  await expect(page.locator('#v6-clock')).toHaveText(/^Same clock/);
  await expect(page.locator('#mixed')).toHaveText(/^Mixed/);
});

test('same offset today but not all year: same now; a family with no answer is not observed', async ({page}) => {
  await open(page, {4: answer(4, '203.0.113.42', estimate('Africa/Lagos'))}, january);
  await expect(page.locator('#v4-clock')).toHaveText(/^Same now/);
  await expect(page.locator('#v6-address')).toHaveText('not observed');
  await expect(page.locator('#notes')).toContainText('IPv6 not observed');
  await expect(page.locator('#notes')).toContainText('not proof that the family is absent');
  await expect(page.locator('#mixed')).toBeHidden();
});

test('the same zones in July: different', async ({page}) => {
  await open(page, {4: answer(4, '203.0.113.42', estimate('Africa/Lagos'))}, july);
  await expect(page.locator('#v4-clock')).toHaveText(/^Different/);
});

test('no database, or no zone: unknown', async ({page}) => {
  await open(page, {
    4: answer(4, '203.0.113.42', null),
    6: answer(6, '2001:db8:a::42', estimate(null)),
  });
  await expect(page.locator('#v4-clock')).toHaveText(/^Unknown/);
  await expect(page.locator('#v4-source')).toHaveText(/^no estimate/);
  await expect(page.locator('#v6-clock')).toHaveText(/^Unknown/);
  await expect(page.locator('#v6-timezone')).toHaveText('unknown');
});

test('a zone this browser does not know: unknown', async ({page}) => {
  await open(page, {4: answer(4, '203.0.113.42', estimate('Test/Nowhere'))});
  await expect(page.locator('#v4-clock')).toHaveText(/^Unknown/);
});

test('every request stays on the page\'s names; /where carries nothing; WebRTC only on the button, no position asked', async ({page}) => {
  const requests = await open(page, {
    4: answer(4, '203.0.113.42', estimate('Europe/Berlin')),
    6: answer(6, '2001:db8:a::42', estimate('Europe/Berlin')),
  });
  await expect(page.locator('#v6-clock')).toHaveText(/^Same clock/);
  expect(await page.evaluate(() => window.peerConnections)).toEqual([]);
  await page.locator('#webrtc').click();
  await expect(page.locator('#candidates li').first()).toBeVisible({timeout: 10000});
  expect(await page.evaluate(() => window.peerConnections)).toEqual(['{"iceServers":[]}']);
  expect(await page.evaluate(() => window.positionsAsked)).toBe(0);

  const names = [name, `v4.${name}`, `v6.${name}`];
  expect(requests.filter((r) => !names.includes(r.url.hostname)).map((r) => r.url.href)).toEqual([]);
  const where = requests.filter((r) => r.url.pathname === '/where');
  expect(where.map((r) => r.url.href).sort()).toEqual([`https://v4.${name}/where`, `https://v6.${name}/where`]);
  for (const r of where) {
    expect(r.method).toBe('GET');
    expect(r.body).toBeNull();
  }
});
