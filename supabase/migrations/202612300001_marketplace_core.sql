-- Tsena Malagasy: isolated marketplace schema
-- Apply only to the dedicated Tsena Malagasy Supabase project.
create extension if not exists pgcrypto;

create type public.market_user_role as enum ('buyer','seller','admin');
create type public.listing_status as enum ('pending','active','rejected','sold','archived');
create type public.order_status as enum ('requested','accepted','declined','completed','cancelled');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  city text,
  avatar_url text,
  role public.market_user_role not null default 'buyer',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  slug text not null unique,
  icon text not null default '📦',
  sort_order int not null default 0,
  is_active boolean not null default true
);

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid not null references public.profiles(id) on delete cascade,
  category_id uuid references public.categories(id) on delete set null,
  title text not null check (char_length(title) between 3 and 100),
  description text not null default '' check (char_length(description) <= 5000),
  price_ariary bigint not null check (price_ariary >= 0),
  condition text not null default 'used' check (condition in ('new','used')),
  city text not null,
  phone_contact text,
  status public.listing_status not null default 'pending',
  rejection_reason text,
  view_count bigint not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.listing_images (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id) on delete cascade,
  storage_path text not null,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  unique(listing_id, storage_path)
);

create table public.favorites (
  user_id uuid not null references public.profiles(id) on delete cascade,
  listing_id uuid not null references public.listings(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id, listing_id)
);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid references public.listings(id) on delete set null,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique(listing_id, buyer_id, seller_id),
  check (buyer_id <> seller_id)
);

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 3000),
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid not null references public.listings(id),
  buyer_id uuid not null references public.profiles(id),
  seller_id uuid not null references public.profiles(id),
  quantity int not null default 1 check (quantity between 1 and 99),
  unit_price_ariary bigint not null check (unit_price_ariary >= 0),
  status public.order_status not null default 'requested',
  buyer_note text not null default '' check (char_length(buyer_note) <= 1000),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (buyer_id <> seller_id)
);

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references public.profiles(id),
  listing_id uuid references public.listings(id) on delete cascade,
  message_id uuid references public.messages(id) on delete cascade,
  reason text not null check (char_length(reason) between 5 and 1000),
  status text not null default 'open' check (status in ('open','reviewing','resolved','dismissed')),
  created_at timestamptz not null default now(),
  check (listing_id is not null or message_id is not null)
);

create table public.admin_audit_log (
  id bigint generated always as identity primary key,
  admin_id uuid references public.profiles(id),
  action text not null,
  target_table text not null,
  target_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index listings_active_created_idx on public.listings(status, created_at desc);
create index listings_category_city_idx on public.listings(category_id, city);
create index listings_seller_idx on public.listings(seller_id, created_at desc);
create index messages_conversation_created_idx on public.messages(conversation_id, created_at);
create index orders_buyer_idx on public.orders(buyer_id, created_at desc);
create index orders_seller_idx on public.orders(seller_id, created_at desc);

insert into public.categories(name,slug,icon,sort_order) values
 ('Lamaody','lamaody','👕',1),('Finday','finday','📱',2),('Trano','trano','🛋️',3),
 ('Fiara','fiara','🚗',4),('Fitaovana','fitaovana','🔧',5),('Sakafo','sakafo','🥭',6),
 ('Fanatanjahantena','fanatanjahantena','⚽',7),('Hafa','hafa','📦',8)
on conflict (slug) do nothing;

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = public as $$
begin new.updated_at = now(); return new; end; $$;

create trigger profiles_updated_at before update on public.profiles
for each row execute function public.set_updated_at();
create trigger listings_updated_at before update on public.listings
for each row execute function public.set_updated_at();
create trigger orders_updated_at before update on public.orders
for each row execute function public.set_updated_at();

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public, auth as $$
begin
  insert into public.profiles(id, full_name, phone)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), new.phone)
  on conflict (id) do nothing;
  return new;
end; $$;
revoke all on function public.handle_new_user() from public, anon, authenticated;
create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

create or replace function public.become_seller()
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Mila miditra aloha'; end if;
  update public.profiles set role='seller' where id=auth.uid() and role='buyer';
end; $$;
revoke all on function public.become_seller() from public;
grant execute on function public.become_seller() to authenticated;

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.listings enable row level security;
alter table public.listing_images enable row level security;
alter table public.favorites enable row level security;
alter table public.conversations enable row level security;
alter table public.messages enable row level security;
alter table public.orders enable row level security;
alter table public.reports enable row level security;
alter table public.admin_audit_log enable row level security;

create policy "users read own profile and admins read all" on public.profiles for select to authenticated
using (id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));

-- Public seller information intentionally excludes private phone numbers.
create view public.public_profiles as
select id, full_name, city, avatar_url, role, created_at
from public.profiles;
grant select on public.public_profiles to anon, authenticated;
create policy "profile owner updates own profile" on public.profiles for update to authenticated
using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy "categories readable" on public.categories for select to anon, authenticated using (is_active or (select auth.uid()) is not null);
create policy "seller reads own listings and public active listings" on public.listings for select to anon, authenticated
using (status='active' or seller_id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));
create policy "seller creates own listings" on public.listings for insert to authenticated
with check (seller_id=(select auth.uid()) and (select role from public.profiles where id=(select auth.uid())) in ('seller','admin') and status='pending');
create policy "seller updates own listings" on public.listings for update to authenticated
using (seller_id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)))
with check (seller_id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));

create or replace function public.protect_listing_moderation()
returns trigger language plpgsql set search_path = public as $fn$
begin
  if old.status is distinct from new.status
     and coalesce(auth.jwt()->'app_metadata'->>'role','') <> 'admin' then
    raise exception 'Ny mpitantana ihany no afaka manova ny satan’ny dokambarotra';
  end if;
  return new;
end; $fn$;
create trigger listings_moderation_guard before update on public.listings
for each row execute function public.protect_listing_moderation();
create policy "listing images follow listing visibility" on public.listing_images for select to anon, authenticated
using (exists(select 1 from public.listings l where l.id=listing_id and (l.status='active' or l.seller_id=(select auth.uid()))));
create policy "seller manages own listing images" on public.listing_images for all to authenticated
using (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())))
with check (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())));
create policy "users manage own favorites" on public.favorites for all to authenticated
using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));
create policy "participants read conversations" on public.conversations for select to authenticated
using (buyer_id=(select auth.uid()) or seller_id=(select auth.uid()));
create policy "buyer starts conversation" on public.conversations for insert to authenticated
with check (buyer_id=(select auth.uid()) and exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=seller_id and l.status='active'));
create policy "participants read messages" on public.messages for select to authenticated
using (exists(select 1 from public.conversations c where c.id=conversation_id and (c.buyer_id=(select auth.uid()) or c.seller_id=(select auth.uid()))));
create policy "participants send messages" on public.messages for insert to authenticated
with check (sender_id=(select auth.uid()) and exists(select 1 from public.conversations c where c.id=conversation_id and (c.buyer_id=(select auth.uid()) or c.seller_id=(select auth.uid()))));
create policy "order participants read" on public.orders for select to authenticated
using (buyer_id=(select auth.uid()) or seller_id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));
create policy "buyer creates order request" on public.orders for insert to authenticated
with check (buyer_id=(select auth.uid()) and status='requested' and exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=seller_id and l.status='active'));
create or replace function public.update_order_status(p_order_id uuid, p_status public.order_status)
returns void language plpgsql security definer set search_path = public as $fn$
declare v_order public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Mila miditra aloha'; end if;
  select * into v_order from public.orders where id=p_order_id for update;
  if not found then raise exception 'Tsy hita ny kaomandy'; end if;
  if auth.uid() = v_order.seller_id then
    if p_status not in ('accepted','declined','completed') then raise exception 'Tsy azo atao io fanovana io'; end if;
  elsif auth.uid() = v_order.buyer_id then
    if p_status <> 'cancelled' or v_order.status <> 'requested' then raise exception 'Tsy azo foanana intsony io kaomandy io'; end if;
  else
    raise exception 'Tsy manana alalana';
  end if;
  update public.orders set status=p_status where id=p_order_id;
end; $fn$;
revoke all on function public.update_order_status(uuid, public.order_status) from public, anon;
grant execute on function public.update_order_status(uuid, public.order_status) to authenticated;
create policy "user creates report" on public.reports for insert to authenticated
with check (reporter_id=(select auth.uid()));
create policy "reporter reads own reports" on public.reports for select to authenticated
using (reporter_id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));
create policy "admin reads audit log" on public.admin_audit_log for select to authenticated
using ((select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));

grant select on public.categories, public.listings, public.listing_images to anon, authenticated;
grant select, insert on public.profiles to authenticated;
grant update(full_name, phone, city, avatar_url) on public.profiles to authenticated;
grant select, insert, update, delete on public.favorites to authenticated;
grant select, insert on public.conversations, public.messages, public.orders to authenticated;
grant select, insert on public.reports to authenticated;
grant select on public.admin_audit_log to authenticated;
