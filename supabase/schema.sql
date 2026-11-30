-- =====================================================================
-- Ruelle Studio — contas de cliente, pedidos, estoque, cupons e painel admin (Supabase)
-- Cole tudo em Supabase → SQL Editor → Run. Pode rodar de novo sem problema.
-- =====================================================================

-- ---------------------------------------------------------------------
-- 1. PERFIS: um por cliente (nome, telefone, endereço salvo)
-- ---------------------------------------------------------------------
create table if not exists public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text check (char_length(full_name) <= 120),
  phone       text check (char_length(phone) <= 30),
  address     text check (char_length(address) <= 200),
  apt         text check (char_length(apt) <= 80),
  city        text check (char_length(city) <= 80),
  state       text check (state is null or state ~ '^[A-Z]{2}$'),
  zip         text check (zip is null or zip ~ '^[0-9]{5}$'),
  lang        text not null default 'en' check (lang in ('en', 'pt')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
alter table public.profiles enable row level security;

-- ---------------------------------------------------------------------
-- 2. ADMINS: quem pode abrir o painel com dados reais.
-- Só dá para adicionar pelo SQL Editor (ninguém vira admin pelo site):
--   insert into public.admins (user_id) select id from auth.users where email = 'seu@email.com';
-- ---------------------------------------------------------------------
create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade
);
alter table public.admins enable row level security;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to anon, authenticated;

drop policy if exists "profiles: read own"   on public.profiles;
drop policy if exists "profiles: insert own" on public.profiles;
drop policy if exists "profiles: update own" on public.profiles;
drop policy if exists "profiles: admin read" on public.profiles;
create policy "profiles: read own"   on public.profiles for select to authenticated using ((select auth.uid()) = id);
create policy "profiles: insert own" on public.profiles for insert to authenticated with check ((select auth.uid()) = id);
create policy "profiles: update own" on public.profiles for update to authenticated using ((select auth.uid()) = id) with check ((select auth.uid()) = id);
create policy "profiles: admin read" on public.profiles for select to authenticated using ((select public.is_admin()));

-- perfil criado sozinho no cadastro
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, lang)
  values (new.id, left(new.raw_user_meta_data ->> 'full_name', 120),
          case when new.raw_user_meta_data ->> 'lang' = 'pt' then 'pt' else 'en' end)
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute procedure public.handle_new_user();
insert into public.profiles (id, full_name)
select u.id, left(u.raw_user_meta_data ->> 'full_name', 120) from auth.users u
on conflict (id) do nothing;

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end; $$;
drop trigger if exists profiles_touch on public.profiles;
create trigger profiles_touch before update on public.profiles for each row execute procedure public.touch_updated_at();

-- ---------------------------------------------------------------------
-- 3. PEDIDOS (pagamento continua simulado; o cartão nunca é salvo, só os 4 últimos números)
-- ---------------------------------------------------------------------
create table if not exists public.orders (
  id            uuid primary key default gen_random_uuid(),
  code          text not null unique check (code ~ '^RS-[0-9]{6}$'),
  user_id       uuid references auth.users (id) on delete cascade,
  status        text not null default 'placed' check (status in ('placed', 'packed', 'shipped', 'delivered', 'cancelled')),
  items         jsonb not null check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) between 1 and 60),
  subtotal      numeric(10,2) not null check (subtotal >= 0),
  discount      numeric(10,2) not null default 0 check (discount >= 0),
  coupon        text check (char_length(coupon) <= 20),
  shipping      numeric(10,2) not null default 0 check (shipping >= 0),
  tax           numeric(10,2) not null default 0 check (tax >= 0),
  total         numeric(10,2) not null check (total >= 0),
  ship_method   text check (ship_method in ('std', 'exp')),
  ship_address  jsonb,
  email         text check (char_length(email) <= 200),
  last4         text check (last4 ~ '^[0-9]{4}$'),
  created_at    timestamptz not null default now()
);
create index if not exists orders_user_created on public.orders (user_id, created_at desc);
create index if not exists orders_created on public.orders (created_at desc);
alter table public.orders enable row level security;

-- cliente lê os próprios pedidos e cria novos (sempre começando em "placed");
-- visitante sem conta também pode criar (pedido como convidado, sem user_id), mas não lê nada;
-- só admin lê todos e muda o status.
drop policy if exists "orders: read own"     on public.orders;
drop policy if exists "orders: insert own"   on public.orders;
drop policy if exists "orders: insert guest" on public.orders;
drop policy if exists "orders: admin read"   on public.orders;
drop policy if exists "orders: admin update" on public.orders;
create policy "orders: read own"     on public.orders for select to authenticated using ((select auth.uid()) = user_id);
create policy "orders: insert own"   on public.orders for insert to authenticated with check ((select auth.uid()) = user_id and status = 'placed');
create policy "orders: insert guest" on public.orders for insert to anon with check (user_id is null and status = 'placed');
create policy "orders: admin read"   on public.orders for select to authenticated using ((select public.is_admin()));
create policy "orders: admin update" on public.orders for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- ---------------------------------------------------------------------
-- 4. ESTOQUE por variação (produto + cor + tamanho)
-- ---------------------------------------------------------------------
create table if not exists public.inventory (
  slug   text not null,
  color  text not null,
  size   text not null,
  qty    integer not null default 0 check (qty >= 0 and qty <= 9999),
  primary key (slug, color, size)
);
alter table public.inventory enable row level security;
drop policy if exists "inventory: read all"     on public.inventory;
drop policy if exists "inventory: admin insert" on public.inventory;
drop policy if exists "inventory: admin update" on public.inventory;
create policy "inventory: read all"     on public.inventory for select to anon, authenticated using (true);
create policy "inventory: admin insert" on public.inventory for insert to authenticated with check ((select public.is_admin()));
create policy "inventory: admin update" on public.inventory for update to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));

-- cada pedido novo dá baixa no estoque (feito pelo banco, não pelo navegador)
create or replace function public.order_takes_stock()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare it jsonb;
begin
  for it in select * from jsonb_array_elements(new.items) loop
    update public.inventory
       set qty = greatest(qty - least(coalesce((it ->> 'qty')::int, 1), 20), 0)
     where slug = it ->> 'slug' and color = it ->> 'k' and size = it ->> 'size';
  end loop;
  return new;
end;
$$;
drop trigger if exists orders_take_stock on public.orders;
create trigger orders_take_stock after insert on public.orders for each row execute procedure public.order_takes_stock();

-- ---------------------------------------------------------------------
-- 5. CUPONS (o painel admin cria, ativa e desativa)
-- ---------------------------------------------------------------------
create table if not exists public.coupons (
  code       text primary key check (code ~ '^[A-Z0-9]{3,20}$'),
  pct        integer not null check (pct between 1 and 90),
  min_total  numeric(10,2) not null default 0 check (min_total >= 0),
  active     boolean not null default true,
  created_at timestamptz not null default now()
);
alter table public.coupons enable row level security;
drop policy if exists "coupons: read active" on public.coupons;
drop policy if exists "coupons: admin all"   on public.coupons;
create policy "coupons: read active" on public.coupons for select to anon, authenticated using (active or (select public.is_admin()));
create policy "coupons: admin all"   on public.coupons for all to authenticated using ((select public.is_admin())) with check ((select public.is_admin()));
insert into public.coupons (code, pct, min_total, active) values
  ('WELCOME10', 10, 0, true), ('RUELLE20', 20, 200, true), ('SUMMER15', 15, 100, false)
on conflict (code) do nothing;

-- ---------------------------------------------------------------------
-- 6. PERMISSÕES das tabelas (projetos novos do Supabase não liberam sozinhos).
-- As regras acima (RLS) continuam valendo por cima disso.
-- ---------------------------------------------------------------------
grant usage on schema public to anon, authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.orders to authenticated;
grant insert on public.orders to anon;
grant select on public.inventory to anon, authenticated;
grant insert, update on public.inventory to authenticated;
grant select on public.coupons to anon, authenticated;
grant insert, update, delete on public.coupons to authenticated;

-- ---------------------------------------------------------------------
-- 7. EXCLUIR MINHA CONTA (apaga login, perfil e pedidos do próprio cliente)
-- ---------------------------------------------------------------------
create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  delete from auth.users where id = auth.uid();
end;
$$;
revoke all on function public.delete_my_account() from public, anon;
grant execute on function public.delete_my_account() to authenticated;

-- ---------------------------------------------------------------------
-- 8. ESTOQUE INICIAL (gerado a partir do catálogo do site; só entra o que ainda não existe)
-- ---------------------------------------------------------------------
-- estoque inicial: mesma fórmula do site (hash de "produto+cor+tamanho"); só entra o que ainda não existe
with p(slug, colors, sizes) as (values
    ('essential-tee', '{white,ash,charcoal,navy}', '{S,M,L,XL}'),
    ('ringer-tee', '{white,cream,grey,sage}', '{S,M,L,XL}'),
    ('pullover-hoodie', '{heather,bone,forest,black}', '{S,M,L,XL}'),
    ('track-jacket', '{black}', '{S,M,L,XL}'),
    ('pique-polo', '{black}', '{S,M,L,XL}'),
    ('cropped-tee', '{white,black,blush,butter}', '{XS,S,M,L}'),
    ('ringer-baby-tee', '{white,cream,pink,sage}', '{XS,S,M,L}'),
    ('cropped-half-zip', '{heather,bone,lilac,black}', '{XS,S,M,L}'),
    ('fitted-tee', '{navy}', '{XS,S,M,L}'),
    ('oversized-sweatshirt', '{white,oat,sage,black}', '{XS,S,M,L,XL}'),
    ('linen-shirt', '{white,sand,sky,olive}', '{XS,S,M,L,XL}'),
    ('chino-pants', '{ecru,khaki,olive,navy,black}', '{S,M,L,XL}'),
    ('relaxed-jeans', '{lightwash,midwash,blackwash}', '{S,M,L,XL}'),
    ('cargo-pants', '{khaki,olive,black,stone}', '{S,M,L,XL}'),
    ('linen-pants', '{ecru,sand,olive,black}', '{S,M,L,XL}'),
    ('chino-shorts', '{stone,navy,olive,ecru}', '{S,M,L,XL}'),
    ('sweat-shorts', '{heather,black,forest,oat}', '{S,M,L,XL}'),
    ('wide-trousers', '{ecru,black,camel,sage}', '{XS,S,M,L}'),
    ('straight-jeans', '{lightwash,midwash,blackwash}', '{XS,S,M,L}'),
    ('satin-skirt', '{champagne,black,sage,blush}', '{XS,S,M,L}'),
    ('linen-shorts', '{white,sand,sky,black}', '{XS,S,M,L}'),
    ('tennis-skirt', '{white,black,sage,pink}', '{XS,S,M,L}'),
    ('wide-sweatpants', '{heather,oat,black,lilac}', '{XS,S,M,L}'),
    ('knit-polo', '{cream,navy,sage,black}', '{S,M,L,XL}'),
    ('oxford-shirt', '{white,sky,pink}', '{S,M,L,XL}'),
    ('henley', '{ecru,charcoal,olive,navy}', '{S,M,L,XL}'),
    ('pocket-tee', '{white,black,sage,sand}', '{S,M,L,XL}'),
    ('rib-tank-m', '{white,black,heather}', '{S,M,L,XL}'),
    ('quarter-zip', '{oat,navy,forest,charcoal}', '{S,M,L,XL}'),
    ('rib-tank-w', '{white,black,butter,blush}', '{XS,S,M,L}'),
    ('bodysuit', '{white,black,mocha,sage}', '{XS,S,M,L}'),
    ('crop-cardigan', '{cream,lilac,butter,black}', '{XS,S,M,L}'),
    ('blazer', '{sand,black,camel}', '{XS,S,M,L}'),
    ('knit-polo-crop', '{white,black,sky,pink}', '{XS,S,M,L}'),
    ('ls-baby-tee', '{white,black,grey,blush}', '{XS,S,M,L}'),
    ('denim-jacket', '{lightwash,midwash,blackwash}', '{XS,S,M,L,XL}'),
    ('coach-jacket', '{stone,black,olive,navy}', '{XS,S,M,L,XL}'),
    ('varsity-jacket', '{sand,navy,forest,black}', '{XS,S,M,L,XL}'),
    ('windbreaker', '{ash,black,sage,navy}', '{XS,S,M,L,XL}'),
    ('overshirt', '{oat,camel,charcoal,olive}', '{XS,S,M,L,XL}'),
    ('puffer-vest', '{cream,black,sage,sand}', '{XS,S,M,L,XL}'),
    ('rib-midi-dress', '{white,black,sage,mocha}', '{XS,S,M,L}'),
    ('linen-shirt-dress', '{white,sand,sky,olive}', '{XS,S,M,L}'),
    ('tee-dress', '{heather,black,oat,sage}', '{XS,S,M,L}'),
    ('slip-dress', '{champagne,black,blush,sky}', '{XS,S,M,L}'),
    ('polo-dress', '{white,black,navy,butter}', '{XS,S,M,L}'),
    ('maxi-knit-dress', '{cream,black,sage,mocha}', '{XS,S,M,L}'),
    ('cable-sweater', '{cream,navy,forest,charcoal}', '{S,M,L,XL}'),
    ('fine-knit', '{white,black,navy,oat}', '{S,M,L,XL}'),
    ('knit-cardigan', '{oat,charcoal,navy,olive}', '{S,M,L,XL}'),
    ('zip-hoodie', '{heather,black,navy,forest}', '{S,M,L,XL}'),
    ('sweatpants', '{heather,black,navy,oat}', '{S,M,L,XL}'),
    ('track-pants', '{ecru,black,olive,navy}', '{S,M,L,XL}'),
    ('cap', '{ecru,black,navy,olive}', '{OS}'),
    ('bucket-hat', '{ecru,black,sage,sand}', '{OS}'),
    ('tote', '{ecru,black,olive}', '{OS}'),
    ('socks', '{white,black,grey}', '{S,M,L}'),
    ('beanie', '{ash,black,oat,forest}', '{OS}'),
    ('belt', '{tan,black,brown}', '{S,M,L,XL}'),
    ('sneakers', '{white,bone,black}', '{7,8,9,10,11,12}'),
    ('slides', '{bone,black,sage,sand}', '{7,8,9,10,11,12}'),
    ('crossbody', '{cream,black,tan,sage}', '{OS}'),
    ('sunglasses', '{black}', '{OS}'),
    ('belt-bag', '{stone,black,olive,navy}', '{OS}'),
    ('chain', '{silver,gold}', '{OS}')
), v as (
  select p.slug, c.color, z.size from p, unnest(p.colors::text[]) as c(color), unnest(p.sizes::text[]) as z(size)
), h as (
  select v.*, (
    select coalesce((
      with recursive r(i, hv) as (
        select 0, 7::bigint
        union all
        select i + 1, (hv * 31 + ascii(substr(v.slug || v.color || v.size, i + 1, 1))) % 4294967296
        from r where i < length(v.slug || v.color || v.size)
      ) select hv from r order by i desc limit 1), 7)
  ) % 11 as r11 from v
)
insert into public.inventory (slug, color, size, qty)
select slug, color, size, case when r11 = 0 then 0 when r11 < 3 then r11 else 3 + (r11 % 9) end from h
on conflict (slug, color, size) do nothing;
