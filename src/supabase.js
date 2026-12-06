import { createClient } from '@supabase/supabase-js';
import { demoClient } from './demo.js';

export const supabase = import.meta.env.VITE_DEMO
  ? demoClient
  : createClient(
      import.meta.env.VITE_SUPABASE_URL,
      import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY || import.meta.env.VITE_SUPABASE_ANON_KEY // either key type works
    );

// Teams log in with their team name. Supabase wants an email, so the name is
// reduced to lowercase letters and digits ("Alpha Wolves" -> alphawolves) plus a fixed domain.
// Capitals, spaces and punctuation therefore do not matter when typing the name.
export const slug = (s) => s.toLowerCase().replace(/[^a-z0-9]+/g, '');
export const emailFor = (name) => `${slug(name)}@tradewars.app`;
