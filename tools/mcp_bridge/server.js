#!/usr/bin/env node
// MCP server for the Threshold debug bridge (src/debug_bridge.lua).
// Speaks MCP over stdio and forwards each tool call to the running game on
// 127.0.0.1:<port> as one JSON line. No npm packages needed: plain Node 18+.
// Setup: docs/tools/mcp-bridge.md.
'use strict';
const net = require('net');
const readline = require('readline');

const PORT = Number(process.env.THRESHOLD_BRIDGE_PORT || 7777);
const HOST = '127.0.0.1';
const TIMEOUT_MS = Number(process.env.THRESHOLD_BRIDGE_TIMEOUT || 60000);

// ---- connection to the game ------------------------------------------------
let sock = null, connecting = null, buf = '', nextId = 1;
const pending = new Map();

function connect() {
  if (sock && !sock.destroyed) return Promise.resolve(sock);
  if (connecting) return connecting;
  connecting = new Promise((resolve, reject) => {
    const s = net.createConnection({ host: HOST, port: PORT });
    s.setEncoding('utf8');
    s.once('connect', () => { sock = s; buf = ''; resolve(s); });
    s.once('error', (e) => { if (sock !== s) reject(new Error(`Game not reachable on ${HOST}:${PORT} (${e.code || e.message}). Start it with: love . --bridge`)); });
    s.on('data', (d) => {
      buf += d;
      let nl;
      while ((nl = buf.indexOf('\n')) >= 0) {
        const line = buf.slice(0, nl); buf = buf.slice(nl + 1);
        let msg; try { msg = JSON.parse(line); } catch { continue; }
        const p = pending.get(msg.id);
        if (p) { pending.delete(msg.id); clearTimeout(p.timer); p.resolve(msg); }
      }
    });
    s.on('close', () => {
      if (sock === s) sock = null;
      for (const [id, p] of pending) { clearTimeout(p.timer); p.reject(new Error('Game closed the connection')); }
      pending.clear();
    });
  }).finally(() => { connecting = null; });
  return connecting;
}

async function call(cmd, args = {}) {
  const s = await connect();
  const id = nextId++;
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => { pending.delete(id); reject(new Error(`No answer to ${cmd} in ${TIMEOUT_MS} ms (game paused in a menu or busy?)`)); }, TIMEOUT_MS);
    pending.set(id, { resolve, reject, timer });
    s.write(JSON.stringify({ ...args, id, cmd }) + '\n');
  });
}

// ---- tools ------------------------------------------------------------------
const num = (d) => ({ type: 'number', description: d });
const str = (d) => ({ type: 'string', description: d });
const TOOLS = [
  { name: 'game_status', cmd: 'status', description: 'Summary of the live game: sim time, current map (field), player position/hull, docked station, entity counts, pause state, fps.', props: {} },
  { name: 'game_eval', cmd: 'eval', description: 'Run Lua inside the running game (main thread, between sim steps). `game` is the live Game object, `data` the content tables, `dump(v, depth)` makes a JSON-safe copy, and require() works (e.g. require("src.cyclers")). An expression is returned directly; statements need `return`. print() output is captured. This can change the world.', props: { code: str('Lua source'), depth: num('How deep to dump returned tables (default 3)'), maxItems: num('Max keys per table (default 200)') }, required: ['code'] },
  { name: 'game_entities', cmd: 'entities', description: 'Live entities (bodies) in the current map, nearest first, with id, kind, name, position, distance and NPC id.', props: { kind: str('Only this kind'), x: num('Centre x (default: player)'), y: num('Centre y'), radius: num('Only within this distance'), limit: num('Max results (default 50)') } },
  { name: 'game_npcs', cmd: 'npcs', description: 'A-Life NPC records (the saved truth), with label, ship, state, area, what is driving it (controller) and whether it has a live body. Pass npc (an id) for one full record.', props: { npc: str('Id of one NPC record to return in full'), faction: str('Filter by faction'), state: str('Filter by record state (travel, transit, docked, dead...)'), location: str('Substring of the location'), limit: num('Max results (default 100)'), depth: num('Dump depth for a single record (default 3)') } },
  { name: 'game_pause', cmd: 'pause', description: 'Freeze the simulation (drawing continues).', props: {} },
  { name: 'game_resume', cmd: 'resume', description: 'Unfreeze the simulation.', props: {} },
  { name: 'game_step', cmd: 'step', description: 'Pause and advance the sim by N fixed 120 Hz steps (120 = one second), with the player input held.', props: { steps: num('Number of steps (default 1, max 72000)') } },
  { name: 'game_screenshot', cmd: 'screenshot', description: 'PNG of the game window as the player sees it.', props: { maxWidth: num('Downscale to at most this width (default 1280)') } },
  { name: 'game_key', cmd: 'key', description: 'Press and release a key in the game, as the player would (e.g. "f5" quicksave, "escape").', props: { key: str('LÖVE key name') }, required: ['key'] },
];

async function runTool(name, args) {
  const t = TOOLS.find((x) => x.name === name);
  if (!t) throw new Error(`Unknown tool ${name}`);
  const msg = await call(t.cmd, args || {});
  if (!msg.ok) return { isError: true, content: [{ type: 'text', text: String(msg.error) }] };
  if (t.cmd === 'screenshot') {
    const r = msg.result;
    return { content: [{ type: 'image', data: r.png, mimeType: 'image/png' }, { type: 'text', text: `window ${r.width}x${r.height}` }] };
  }
  return { content: [{ type: 'text', text: JSON.stringify(msg.result, null, 1) }] };
}

// ---- MCP over stdio (newline-delimited JSON-RPC) -----------------------------
function send(obj) { process.stdout.write(JSON.stringify(obj) + '\n'); }

const rl = readline.createInterface({ input: process.stdin });
rl.on('line', async (line) => {
  if (!line.trim()) return;
  let req; try { req = JSON.parse(line); } catch { return; }
  const { id, method, params } = req;
  const reply = (result) => id !== undefined && send({ jsonrpc: '2.0', id, result });
  const fail = (code, message) => id !== undefined && send({ jsonrpc: '2.0', id, error: { code, message } });
  try {
    if (method === 'initialize') {
      reply({ protocolVersion: (params && params.protocolVersion) || '2025-06-18', capabilities: { tools: {} }, serverInfo: { name: 'threshold-bridge', version: '1.0.0' } });
    } else if (method === 'tools/list') {
      reply({ tools: TOOLS.map((t) => ({ name: t.name, description: t.description, inputSchema: { type: 'object', properties: t.props, required: t.required || [] } })) });
    } else if (method === 'tools/call') {
      try { reply(await runTool(params.name, params.arguments)); }
      catch (e) { reply({ isError: true, content: [{ type: 'text', text: e.message }] }); }
    } else if (method === 'ping') {
      reply({});
    } else if (id !== undefined) {
      fail(-32601, `Method not found: ${method}`);
    }
  } catch (e) { fail(-32603, e.message); }
});
