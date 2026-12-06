-- ============================================================
-- TRADEWARS database. Paste all of this into the Supabase
-- SQL Editor and click Run. Safe to run once on a fresh project.
-- ============================================================

-- ---------- Tables ----------
create table game_state (
  id             int primary key default 1 check (id = 1),
  round          int  not null default 0,
  total_rounds   int  not null default 6,
  status         text not null default 'not_started'
                 check (status in ('not_started','open','closed','finished')),
  headline       text not null default '',
  ends_at        timestamptz,
  starting_cash  numeric(14,2) not null default 1000000,
  baseline_round int  not null default -1,
  grace_seconds  int  not null default 5
);
insert into game_state (id) value s (1);

create table companies (
  id          serial primary key,
  name        text not null unique,
  sector      text not null,
  price       numeric(12,2) check (price > 0),   -- empty until the admin sets it
  prev_price  numeric(12,2),
  start_price numeric(12,2)
);

create table teams (
  id       uuid primary key references auth.users(id) on delete cascade,
  name     text not null unique,
  username text not null unique,
  cash     numeric(14,2) not null check (cash >= 0)
);

create table admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);

create table holdings (
  team_id    uuid not null references teams(id) on delete cascade,
  company_id int  not null references companies(id) on delete cascade,
  shares     int  not null check (shares >= 0),
  primary key (team_id, company_id)
);

create table trades (
  id         bigserial primary key,
  team_id    uuid not null references teams(id) on delete cascade,
  company_id int  not null references companies(id) on delete cascade,
  round      int  not null,
  side       text not null check (side in ('buy','sell')),
  shares     int  not null,
  price      numeric(12,2) not null,
  amount     numeric(14,2) not null,
  created_at timestamptz not null default now()
);
create index trades_team_idx on trades (team_id, id desc);

-- ---------- Starting companies (names and sectors only; set the prices in the admin panel) ----------
insert into companies (name, sector) values
 ('ByteForge Systems',     'IT'),
 ('Cloudwave Digital',     'IT'),
 ('Voltara Motors',        'Electric vehicles'),
 ('Zenor EV',              'Electric vehicles'),
 ('Petrova Energy',        'Oil'),
 ('Sandstone Oil and Gas', 'Oil'),
 ('AgriNova Fertilizers',  'Agriculture'),
 ('TerraGrow Agro',        'Agriculture'),
 ('Pure Pantry Foods',     'Food'),
 ('Crunchly Snacks',       'Food');

-- ---------- Row Level Security: who can READ what ----------
-- Nobody can write to any table directly. All writes go through the functions below.
alter table game_state enable row level security;
alter table companies  enable row level security;
alter table teams      enable row level security;
alter table admins     enable row level security;
alter table holdings   enable row level security;
alter table trades     enable row level security;

create policy "read game"     on game_state for select to authenticated using (true);
create policy "read companies" on companies for select to authenticated using (true);
create policy "own team"      on teams    for select to authenticated using (id = auth.uid());
create policy "own holdings"  on holdings for select to authenticated using (team_id = auth.uid());
create policy "own trades"    on trades   for select to authenticated using (team_id = auth.uid());
-- admins table: no policy, so it can only be read through functions.

-- ---------- Helper functions ----------
create or replace function is_admin() returns boolean
language sql security definer stable set search_path = public as $$
  select exists (select 1 from admins where user_id = auth.uid())
$$;

create or replace function my_role() returns text
language sql security definer stable set search_path = public as $$
  select case
    when exists (select 1 from admins where user_id = auth.uid()) then 'admin'
    when exists (select 1 from teams  where id = auth.uid())      then 'team'
    else 'none' end
$$;

create or replace function server_time() returns timestamptz
language sql stable as $$ select now() $$;

-- ---------- The trade function (all the trading rules live here) ----------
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

-- ---------- Admin functions ----------


create or replace function admin_set_headline(p_text text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  update game_state set headline = coalesce(p_text, '') where id = 1;
end $$;





create or replace function admin_extend_round(p_minutes int) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  update game_state set ends_at = ends_at + (p_minutes * interval '1 minute')
   where id = 1 and status = 'open';
end $$;

create or replace function admin_leaderboard()
returns table (team_name text, cash numeric, holdings_value numeric, total numeric)
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  return query
    select t.name,
           t.cash,
           coalesce(sum(h.shares * c.price), 0)::numeric,
           (t.cash + coalesce(sum(h.shares * c.price), 0))::numeric
      from teams t
      left join holdings h on h.team_id = t.id
      left join companies c on c.id = h.company_id
     group by t.id
     order by 4 desc, t.name;
end $$;

-- Wipes all trades and resets cash, prices and rounds. For mock runs.


-- ---------- Company management ----------
create or replace function admin_add_company(p_name text, p_sector text, p_price numeric) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'Enter a company name'; end if;
  if p_price is null or p_price <= 0 then raise exception 'Price must be above zero'; end if;
  if exists (select 1 from companies where lower(name) = lower(trim(p_name))) then
    raise exception 'A company with that name already exists';
  end if;
  insert into companies (name, sector, price, prev_price, start_price)
  values (trim(p_name), coalesce(nullif(trim(p_sector), ''), 'Other'), p_price, p_price, p_price);
end $$;

create or replace function admin_update_company(p_id int, p_name text, p_sector text) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_admin() then raise exception 'Admins only'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'Company name cannot be empty'; end if;
  if exists (select 1 from companies where lower(name) = lower(trim(p_name)) and id <> p_id) then
    raise exception 'A company with that name already exists';
  end if;
  update companies set name = trim(p_name), sector = coalesce(nullif(trim(p_sector), ''), 'Other')
   where id = p_id;
end $$;

-- Removing a company refunds every team the current value of its shares first.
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

-- ---------- Round history, reset, last-second handling ----------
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
  -- Remove every team, including its login. The admin login is kept.
  delete from auth.users where id in (select id from teams);
  delete from teams where true;
  -- Prices are cleared too: they must be entered again before Round 1 can start.
  update companies set price = null, prev_price = null, start_price = null where true;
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

-- ---------- Live updates ----------
alter publication supabase_realtime add table game_state, companies, teams, holdings, trades;
