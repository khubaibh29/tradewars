// Creates one login per team (from teams.txt) plus one admin login.
// Run from the project folder:  npm run create-teams
// Writes credentials.csv: print it and hand each team its row.
import { createClient } from '@supabase/supabase-js';
import fs from 'node:fs';
import crypto from 'node:crypto';

const url = process.env.SUPABASE_URL;
const key = process.env.SUPABASE_SECRET_KEY || process.env.SUPABASE_SERVICE_ROLE_KEY;
if (!url || !key) {
  console.error('Missing SUPABASE_URL or SUPABASE_SECRET_KEY. Fill in .env.scripts first.');
  process.exit(1);
}
const sb = createClient(url, key, { auth: { autoRefreshToken: false, persistSession: false } });

const ALPHA = 'abcdefghjkmnpqrstuvwxyz23456789'; // no look-alike characters
const pw = (n = 8) => Array.from(crypto.randomBytes(n), (b) => ALPHA[b % ALPHA.length]).join('');

const names = fs.readFileSync('teams.txt', 'utf8').split(/\r?\n/).map((s) => s.trim()).filter((s) => s && !s.startsWith('#'));
if (names.length === 0) { console.error('teams.txt has no team names yet. Add one per line and run again.'); process.exit(1); }
const { data: gs, error: ge } = await sb.from('game_state').select('starting_cash').eq('id', 1).single();
if (ge) { console.error('Could not read the database. Did you run schema.sql?', ge.message); process.exit(1); }

async function makeUser(username, password) {
  const { data, error } = await sb.auth.admin.createUser({
    email: `${username}@tradewars.app`, password, email_confirm: true,
  });
  if (error) throw error;
  return data.user.id;
}

const slug = (x) => x.toLowerCase().replace(/[^a-z0-9]+/g, '');
const used = new Set(['admin']);
const rows = [['role', 'name_to_type_at_login', 'password']];

try {
  const p = pw(10);
  const id = await makeUser('admin', p);
  const { error } = await sb.from('admins').insert({ user_id: id });
  if (error) throw error;
  rows.push(['admin', 'admin', p]);
  console.log('Created admin');
} catch (e) { console.log('Admin skipped:', e.message); }

for (let i = 0; i < names.length; i++) {
  const username = slug(names[i]);
  const p = pw();
  if (!username || used.has(username)) { console.log('Skipped', names[i], '- name is empty or too similar to another team'); continue; }
  used.add(username);
  try {
    const id = await makeUser(username, p);
    const { error } = await sb.from('teams').insert({ id, name: names[i], username, cash: gs.starting_cash });
    if (error) throw error;
    rows.push(['team', names[i], p]);
    console.log('Created', names[i]);
  } catch (e) { console.log('Skipped', names[i], '-', e.message); }
}

fs.writeFileSync('credentials.csv', rows.map((r) => r.map((c) => `"${c}"`).join(',')).join('\n'));
console.log('\nSaved credentials.csv. Keep it private.');
