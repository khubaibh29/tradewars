-- Prices are empty after a reset and must be set before Round 1 can start.
-- Run this ONLY if you already ran an older schema.sql (after the earlier migration files).
alter table companies alter column price       drop not null;
alter table companies alter column prev_price  drop not null;
alter table companies alter column start_price drop not null;

create or replace function place_order(p_company int, p_side text, p_amount numeric)
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  gs game_state%rowtype;
  t  teams%rowtype;
  c  companies%rowtype;
  n  int;
  owned int;
  cost numeric;
begin
  if auth.uid() is null then raise exception 'Not logged in'; end if;

  -- Lock this team's row: two laptops of the same team are processed one after the other.
  select * into t from teams where id = auth.uid() for update;
  if not found then raise exception 'Only team accounts can trade'; end if;

  select * into gs from game_state where id = 1;
  if gs.status <> 'open' or gs.ends_at is null
     or now() >= gs.ends_at + (gs.grace_seconds * interval '1 second') then
    raise exception 'Trading is closed';
  end if;

  select * into c from companies where id = p_company;
  if not found then raise exception 'Unknown company'; end if;
  if c.price is null then raise exception 'This company has no price yet'; end if;

  if p_amount is null or p_amount <= 0 then raise exception 'Enter an amount'; end if;

  n := floor(p_amount / c.price);
  if n < 1 then
    raise exception 'That amount is less than the price of one share (%)', c.price;
  end if;
  cost := n * c.price;

  if p_side = 'buy' then
    if cost > t.cash then raise exception 'Not enough cash'; end if;
    update teams set cash = cash - cost where id = t.id;
    insert into holdings (team_id, company_id, shares) values (t.id, c.id, n)
      on conflict (team_id, company_id) do update set shares = holdings.shares + n;
  elsif p_side = 'sell' then
    select shares into owned from holdings where team_id = t.id and company_id = c.id;
    owned := coalesce(owned, 0);
    if n > owned then
      raise exception 'You only own % share(s) of %', owned, c.name;
    end if;
    update holdings set shares = shares - n where team_id = t.id and company_id = c.id;
    update teams set cash = cash + cost where id = t.id;
  else
    raise exception 'Invalid order type';
  end if;

  insert into trades (team_id, company_id, round, side, shares, price, amount)
  values (t.id, c.id, gs.round, p_side, n, c.price, cost);

  return jsonb_build_object('shares', n, 'cost', cost);
end $$;

create or replace function admin_set_prices(p jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare gs game_state%rowtype;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into gs from game_state where id = 1;
  -- Save the finished round's results before any price moves.
  if gs.round >= 1 and (gs.status <> 'open'
      or now() >= gs.ends_at + (gs.grace_seconds * interval '1 second')) then
    perform 1 from teams for update;
    perform take_snapshot(gs.round);
  end if;
  if gs.baseline_round <> gs.round then
    update companies set prev_price = price where true;
    update game_state set baseline_round = gs.round where id = 1;
  end if;
  update companies c
     set price = (x->>'price')::numeric
    from jsonb_array_elements(p) x
   where c.id = (x->>'id')::int and (x->>'price')::numeric > 0;
  -- Prices set before Round 1 become the starting prices that a reset returns to.
  if gs.round = 0 then
    update companies set start_price = price, prev_price = price where price is not null;
  end if;
end $$;

create or replace function admin_start_round(p_minutes int default 15) returns void
language plpgsql security definer set search_path = public as $$
declare gs game_state%rowtype; nr int;
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  select * into gs from game_state where id = 1 for update;
  if gs.status = 'open' then
    if now() < gs.ends_at + (gs.grace_seconds * interval '1 second') then
      raise exception 'A round is already open';
    end if;
    -- The previous round ran out of time but was never closed: close it properly first.
    perform 1 from teams for update;
    perform take_snapshot(gs.round);
  end if;
  if gs.round >= gs.total_rounds then raise exception 'All rounds are finished'; end if;
  if gs.round = 0 and not exists (select 1 from companies) then
    raise exception 'Add at least one company before starting Round 1';
  end if;
  if gs.round = 0 and exists (select 1 from companies where price is null or price <= 0) then
    raise exception 'Set a price for every company before starting Round 1';
  end if;
  update game_state
     set round = round + 1, status = 'open', ends_at = now() + (p_minutes * interval '1 minute')
   where id = 1 returning round into nr;
  insert into rounds (round, headline) values (nr, gs.headline)
  on conflict (round) do update set headline = excluded.headline, started_at = now();
end $$;

create or replace function admin_reset_game() returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  perform 1 from teams for update;
  delete from round_results where true;
  delete from rounds        where true;
  delete from trades        where true;
  delete from holdings      where true;
  -- Remove every team, including its login. The admin login is kept.
  delete from auth.users where id in (select id from teams);
  delete from teams where true;
  -- Prices are cleared too: they must be entered again before Round 1 can start.
  update companies set price = null, prev_price = null, start_price = null where true;
  update game_state
     set round = 0, status = 'not_started', headline = '', ends_at = null, baseline_round = -1
   where id = 1;
end $$;

create or replace function admin_delete_company(p_id int) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  if exists (select 1 from game_state where id = 1 and status = 'open') then
    raise exception 'Close the open round before removing a company';
  end if;
  update teams t set cash = t.cash + s.v
    from (select h.team_id, coalesce(sum(h.shares * c.price), 0) v
            from holdings h join companies c on c.id = h.company_id
           where h.company_id = p_id group by h.team_id) s
   where t.id = s.team_id;
  delete from companies where id = p_id;
end $$;
