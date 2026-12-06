-- Adds add / rename / remove company support.
-- Run this ONLY if you already ran an older schema.sql. A fresh schema.sql already includes it.
alter table trades drop constraint if exists trades_company_id_fkey;
alter table trades add constraint trades_company_id_fkey
  foreign key (company_id) references companies(id) on delete cascade;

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
    from (select h.team_id, sum(h.shares * c.price) v
            from holdings h join companies c on c.id = h.company_id
           where h.company_id = p_id group by h.team_id) s
   where t.id = s.team_id;
  delete from companies where id = p_id;
end $$;
