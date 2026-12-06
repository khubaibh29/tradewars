import { useCallback, useEffect, useRef, useState } from 'react';
import { supabase } from './supabase';

// Loads the game and keeps it fresh: live updates from Supabase plus a
// slow poll as a safety net for weak venue Wi-Fi.
export function useGame(isTeam) {
  const [data, setData] = useState(null);
  const [error, setError] = useState('');
  const offset = useRef(0); // server time minus this device's time, in ms
  const debounce = useRef(null);

  const load = useCallback(async () => {
    try {
      const t0 = Date.now();
      const [gs, co, st] = await Promise.all([
        supabase.from('game_state').select('*').eq('id', 1).single(),
        supabase.from('companies').select('*').order('id'),
        supabase.rpc('server_time'),
      ]);
      if (gs.error) throw gs.error;
      if (co.error) throw co.error;
      if (!st.error && st.data) {
        offset.current = new Date(st.data).getTime() - (t0 + Date.now()) / 2;
      }
      let team = null, holdings = [], trades = [], rounds = [], results = [];
      if (isTeam) {
        const [tm, ho, tr, ro, re] = await Promise.all([
          supabase.from('teams').select('*').single(),
          supabase.from('holdings').select('*'),
          supabase.from('trades').select('*').order('id', { ascending: false }).limit(1000),
          supabase.from('rounds').select('*').order('round'),
          supabase.from('round_results').select('*').order('round'),
        ]);
        if (tm.error) throw tm.error;
        if (ho.error) throw ho.error;
        if (tr.error) throw tr.error;
        team = tm.data; holdings = ho.data; trades = tr.data;
        rounds = ro.data || []; results = re.data || [];
      }
      setData({ game: gs.data, companies: co.data, team, holdings, trades, rounds, results });
      setError('');
    } catch (e) {
      setError(e.message || 'Connection problem');
    }
  }, [isTeam]);

  useEffect(() => {
    load();
    const poll = setInterval(load, 5000);
    const channel = supabase
      .channel('tradewars-live')
      .on('postgres_changes', { event: '*', schema: 'public' }, () => {
        clearTimeout(debounce.current);
        debounce.current = setTimeout(load, 300);
      })
      .subscribe();
    return () => {
      clearInterval(poll);
      clearTimeout(debounce.current);
      supabase.removeChannel(channel);
    };
  }, [load]);

  return { data, error, reload: load, offset };
}

// Server-corrected clock that ticks four times a second.
export function useNow(offsetRef) {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    const i = setInterval(() => setNow(Date.now()), 250);
    return () => clearInterval(i);
  }, []);
  return now + offsetRef.current;
}

// Remembers the longest remaining time seen this round, so the timer ring knows its full length.
export function useRingTotal(round, remaining) {
  const max = useRef(900);
  const last = useRef(-1);
  if (last.current !== round) { last.current = round; max.current = Math.max(remaining, 1); }
  if (remaining > max.current) max.current = remaining;
  return max.current;
}
