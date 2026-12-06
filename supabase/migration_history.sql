-- Round history, safer reset and last-second handling.
-- Run this ONLY if you already ran an older schema.sql. A fresh schema.sql already includes it.

create table rounds (
  round      int primary key,
  headline   text not null default '',
  started_at timestamptz not null default now()
);
create table round_results (
  team_id        uuid not null references teams(id) on delete cascade,
  round          int  not null,
  cash           numeric(14,2) not null,
  holdings_value numeric(14,2) not null,
  total          numeric(14,2) not null,
  primary key (team_id, round)
);
alter table rounds        enable row level security;
alter table round_results enable row level security;
create policy "read rounds" on rounds        for select to authenticated using (true);
create policy "own results" on round_results for select to authenticated using (team_id = auth.uid());

-- Records every team's cash, shares value and total at the end of a round.
-- The first snapshot of a round wins, so it always reflects the prices of that round.
create or replace function take_snapshot(r int) returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into round_results (team_id, round, cash, holdings_value, total)
  select t.id, r, t.cash,
         coalesce(sum(h.shares * c.price), 0),
         t.cash + coalesce(sum(h.shares * c.price), 0)
    from teams t
    left join holdings h on h.team_id = t.id
    left join companies c on c.id = h.company_id
   group by t.id
  on conflict (team_id, round) do nothing;
end $$;
revoke all on function take_snapshot(int) from public, anon, authenticated;

create or replace function admin_set_prices(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare gs game_state%rowtype;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into gs from game_state where id = 1;
  -- Save the finished round's results before any price moves.
  if gs.round >= 1 and gs.status <> 'open' then perform take_snapshot(gs.round); end if;
  if gs.baseline_round <> gs.round then
    update companies set prev_price = price where true;
    update game_state set baseline_round = gs.round where id = 1;
  end if;
  update companies c
     set price = (x->>'price')::numeric
    from jsonb_array_elements(p) x
   where c.id = (x->>'id')::int and (x->>'price')::numeric > 0;
  -- Prices set before Round 1 become the starting prices that a reset returns to.
  if gs.round = 0 then update companies set start_price = price, prev_price = price where true; end if;
end $$;

create or replace function admin_start_round(p_minutes int default 15) returns void
language plpgsql security definer set search_path = public as $$
declare gs game_state%rowtype; nr int;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into gs from game_state where id = 1 for update;
  if gs.status = 'open' then raise exception 'A round is already open'; end if;
  if gs.round >= gs.total_rounds then raise exception 'All rounds are finished'; end if;
  update game_state
     set round = round + 1, status = 'open', ends_at = now() + (p_minutes * interval '1 minute')
   where id = 1 returning round into nr;
  insert into rounds (round, headline) values (nr, gs.headline)
  on conflict (round) do update set headline = excluded.headline, started_at = now();
end $$;

create or replace function admin_close_round() returns void
language plpgsql security definer set search_path = public as $$
declare r int;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  -- Wait for any order that is being processed right now, so the snapshot includes it.
  perform 1 from teams for update;
  update game_state
     set status = case when round >= total_rounds then 'finished' else 'closed' end, ends_at = now()
   where id = 1 and status = 'open' returning round into r;
  if r is not null then perform take_snapshot(r); end if;
end $$;

-- Wipes all team data and history. Companies keep their names and sectors and return to starting prices.
create or replace function admin_reset_game() returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  perform 1 from teams for update;
  delete from round_results where true;
  delete from rounds        where true;
  delete from trades        where true;
  delete from holdings      where true;
  update companies set price = start_price, prev_price = start_price where true;
  update teams set cash = (select starting_cash from game_state where id = 1) where true;
  update game_state
     set round = 0, status = 'not_started', headline = '', ends_at = null, baseline_round = -1
   where id = 1;
end $$;

create or replace function admin_round_results()
returns table (team_name text, round_no int, cash numeric, holdings_value numeric, total numeric)
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  return query
    select t.name, rr.round, rr.cash, rr.holdings_value, rr.total
      from round_results rr join teams t on t.id = rr.team_id
     order by t.name, rr.round;
end $$;
