// Uptime Kuma, set up before anything can reach it. The compose file runs
// this ahead of the server, which it starts once this exits. Meanwhile a copy
// of the server listens on 127.0.0.1:3002 alone, which nothing outside the
// container reaches, and this drives it over its socket API, as its dashboard
// would:
//
// - while the database doesn't have the update check off (a fresh volume),
//   the copy runs with every outbound call sent to a closed local port, so
//   not even its first check leaves, and this makes the admin account from
//   the admin_password secret and turns the check off;
// - on every start, it signs in as admin (setting the password back to the
//   secret's if it differs), keeps the dashboard's sign-in on, makes the
//   monitors match STATUS_MONITORS, and the status page STATUS_NAME and
//   STATUS_DOMAIN, the page / and the domain show.
//
// The first-run page is never served to anyone: the server that faces the
// site starts on a database that has its admin already.
"use strict";

const { spawn, spawnSync } = require("node:child_process");
const fs = require("node:fs");
const { io } = require("/app/node_modules/socket.io-client");

const DB = "/app/data/kuma.db";
const PORT = "3002";
const USERNAME = "admin";
// axios, which the update check uses, takes these; a closed port refuses.
const NO_OUTBOUND = { http_proxy: "http://127.0.0.1:9", https_proxy: "http://127.0.0.1:9", no_proxy: "" };

const password = fs.readFileSync("/run/secrets/admin_password", "utf8").trim();
const name = process.env.STATUS_NAME;
const domain = process.env.STATUS_DOMAIN;
const slug = name.toLowerCase().replace(/[^a-z0-9]+/g, "-").replace(/^-+|-+$/g, "") || "status";
const monitors = parseMonitors(process.env.STATUS_MONITORS);

// `[Group /] Name | https://… or tcp://host:port`, one a line; none (or
// nothing) checks the site's own front page.
function parseMonitors(text) {
    let lines = (text || "")
        .split("\n")
        .map((line) => line.trim())
        .filter((line) => line && !line.startsWith("#"));
    if (lines.length === 0 || (lines.length === 1 && lines[0] === "none")) {
        lines = [`Website | https://${domain}/`];
    }
    return lines.map((line) => {
        const bar = line.indexOf("|");
        if (bar < 0) {
            throw new Error(`monitors: "${line}" is not [Group /] Name | target`);
        }
        const label = line.slice(0, bar).trim();
        const target = line.slice(bar + 1).trim();
        const slash = label.indexOf("/");
        const group = slash < 0 ? "Services" : label.slice(0, slash).trim();
        const monitorName = slash < 0 ? label : label.slice(slash + 1).trim();
        if (/^https?:\/\/./.test(target)) {
            return { group, name: monitorName, type: "http", url: target };
        }
        const tcp = /^tcp:\/\/(.+):(\d+)$/.exec(target);
        if (tcp) {
            return { group, name: monitorName, type: "port", hostname: tcp[1], port: Number(tcp[2]) };
        }
        throw new Error(`monitors: "${target}" is neither an http(s):// URL nor tcp://host:port`);
    });
}

const key = (m) => [m.name, m.type, m.type === "http" ? m.url : `${m.hostname}:${m.port}`].join("\n");

// What the dashboard sends for a new monitor, Uptime Kuma's defaults, but
// up below 500: a 404 or a login wall is up.
const newMonitor = (m) => ({
    type: m.type,
    name: m.name,
    url: m.url ?? "https://",
    hostname: m.hostname ?? null,
    port: m.port ?? null,
    method: "GET",
    interval: 60,
    retryInterval: 60,
    resendInterval: 0,
    maxretries: 0,
    timeout: 48,
    maxredirects: 10,
    accepted_statuscodes: ["200-299", "300-399", "400-499"],
    ignoreTls: false,
    upsideDown: false,
    notificationIDList: {},
    conditions: [],
    kafkaProducerBrokers: [],
    kafkaProducerSaslOptions: { mechanism: "None" },
    rabbitmqNodes: [],
});

function call(socket, event, ...args) {
    return new Promise((resolve, reject) => {
        socket.timeout(60000).emit(event, ...args, (err, res) => {
            if (err) {
                reject(new Error(`${event}: no answer`));
            } else {
                resolve(res);
            }
        });
    });
}

function ok(res, what) {
    if (!res || !res.ok) {
        throw new Error(`${what}: ${res ? res.msg : "no answer"}`);
    }
    return res;
}

// Runs a copy of the server on the loopback port, hands `work` its socket
// and the lists it sends at sign-in, and stops the copy.
async function withServer(env, work) {
    const child = spawn("node", ["server/server.js"], {
        cwd: "/app",
        stdio: "inherit",
        env: { ...process.env, ...env, UPTIME_KUMA_HOST: "127.0.0.1", UPTIME_KUMA_PORT: PORT },
    });
    let stopping = false;
    const exited = new Promise((resolve) => child.once("exit", resolve));
    const died = exited.then((code) => {
        if (!stopping) {
            throw new Error(`the server exited (${code}) during setup`);
        }
    });
    died.catch(() => {});
    const socket = io(`http://127.0.0.1:${PORT}`, { transports: ["websocket"], reconnectionDelay: 500 });
    const lists = { monitorList: {}, statusPageList: {} };
    socket.on("monitorList", (list) => (lists.monitorList = list));
    socket.on("statusPageList", (list) => (lists.statusPageList = list));
    // The server takes events only once it says whether a sign-in is needed.
    const ready = new Promise((resolve) => {
        socket.once("loginRequired", resolve);
        socket.once("autoLogin", resolve);
    });
    try {
        await Promise.race([ready, died]);
        return await Promise.race([work(socket, lists), died]);
    } finally {
        socket.close();
        stopping = true;
        child.kill("SIGTERM");
        await exited;
    }
}

// Upstream's own tool, which asks for the password twice on its terminal.
function resetPassword() {
    return new Promise((resolve, reject) => {
        const tool = spawn("node", ["extra/reset-password.js"], { cwd: "/app", stdio: ["pipe", "pipe", "inherit"] });
        tool.stdout.on("data", (chunk) => {
            if (chunk.toString().includes("Password: ")) {
                tool.stdin.write(`${password}\n`);
            }
        });
        tool.once("exit", (code) => (code === 0 ? resolve() : reject(new Error(`reset-password exited ${code}`))));
    });
}

// A copy of the server, signed in as admin, made first if there is none.
async function signedIn(env, work) {
    for (let attempt = 0; ; attempt++) {
        const done = await withServer(env, async (socket, lists) => {
            if (await call(socket, "needSetup")) {
                ok(await call(socket, "setup", USERNAME, password), "setup");
                console.log("setup: made the admin account");
            }
            const res = await call(socket, "login", { username: USERNAME, password, token: "" });
            if (res.tokenRequired) {
                console.log("setup: two-factor sign-in is on, so the monitors and the page stay as they are");
                return true;
            }
            if (!res.ok && res.msg === "authIncorrectCreds" && attempt === 0) {
                return false;
            }
            ok(res, "sign-in");
            await work(socket, lists);
            return true;
        });
        if (done) {
            return;
        }
        console.log("setup: the admin password is not the secret's; setting it");
        await resetPassword();
    }
}

// The rest stays as the dashboard left it, but the dashboard always asks for
// the password.
async function settings(socket, extra) {
    const current = ok(await call(socket, "getSettings"), "getSettings").data;
    const wanted = { ...current, checkUpdate: false, trustProxy: true, disableAuth: false, ...extra };
    ok(await call(socket, "setSettings", wanted, password), "setSettings");
}

async function syncMonitors(socket, current) {
    const wanted = new Set(monitors.map(key));
    const ids = new Map();
    for (const m of Object.values(current)) {
        if (wanted.has(key(m)) && !ids.has(key(m))) {
            ids.set(key(m), m.id);
        } else {
            ok(await call(socket, "deleteMonitor", m.id, false), `deleting monitor ${m.name}`);
        }
    }
    for (const m of monitors) {
        if (!ids.has(key(m))) {
            ids.set(key(m), ok(await call(socket, "add", newMonitor(m)), `adding monitor ${m.name}`).monitorID);
        }
    }
    const groups = [];
    for (const m of monitors) {
        let group = groups.find((g) => g.name === m.group);
        if (!group) {
            groups.push((group = { name: m.group, monitorList: [] }));
        }
        group.monitorList.push({ id: ids.get(key(m)) });
    }
    return groups;
}

// The oldest status page is this one; any other is the operator's.
async function syncPage(socket, pages, groups) {
    const page = Object.values(pages).sort((a, b) => a.id - b.id)[0];
    if (!page) {
        ok(await call(socket, "addStatusPage", name, slug), "adding the status page");
    }
    const from = page ? page.slug : slug;
    const current = ok(await call(socket, "getStatusPage", from), "reading the status page").config;
    const config = { ...current, slug, title: name, domainNameList: [domain] };
    ok(await call(socket, "saveStatusPage", from, config, config.icon, groups), "saving the status page");
}

function updateCheckOff() {
    if (!fs.existsSync(DB)) {
        return false;
    }
    const out = spawnSync("sqlite3", [DB, "SELECT value FROM setting WHERE key = 'checkUpdate'"], { encoding: "utf8" });
    return out.status === 0 && out.stdout.trim() === "false";
}

async function main() {
    if (!updateCheckOff()) {
        await signedIn(NO_OUTBOUND, (socket) => settings(socket, {}));
        console.log("setup: the update check is off");
    }
    await signedIn({}, async (socket, lists) => {
        const groups = await syncMonitors(socket, lists.monitorList);
        await syncPage(socket, lists.statusPageList, groups);
        await settings(socket, { entryPage: `statusPage-${slug}` });
    });
    console.log(`setup: ${monitors.length} monitors on the status page ${slug}, for ${domain}`);
}

main().then(
    () => process.exit(0),
    (err) => {
        console.error(`setup: ${err.message}`);
        process.exit(1);
    }
);
