-- Derive trusted seller and price values from the active listing on every order
create or replace function public.validate_market_order()
returns trigger language plpgsql set search_path = public as $validate$
declare v_listing public.listings%rowtype;
begin
  if auth.uid() is null or new.buyer_id <> auth.uid() then raise exception 'Tsy afaka mamorona kaomandy amin’ny anaran’olon-kafa'; end if;
  select * into v_listing from public.listings where id=new.listing_id and status='active';
  if not found then raise exception 'Tsy misy intsony io entana io'; end if;
  if v_listing.seller_id=auth.uid() then raise exception 'Tsy afaka mividy ny entanao ianao'; end if;
  new.seller_id := v_listing.seller_id;
  new.unit_price_ariary := v_listing.price_ariary;
  new.status := 'requested';
  return new;
end; $validate$;
create trigger orders_validate_before_insert before insert on public.orders
for each row execute function public.validate_market_order();
