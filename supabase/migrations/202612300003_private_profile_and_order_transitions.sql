-- Private self-profile RPC and strict order state transitions
create or replace function public.get_my_profile()
returns table(id uuid, full_name text, phone text, city text, avatar_url text, role public.market_user_role)
language sql stable security definer set search_path = public
as $profile$
  select p.id,p.full_name,p.phone,p.city,p.avatar_url,p.role
  from public.profiles p where p.id = (select auth.uid());
$profile$;
revoke all on function public.get_my_profile() from public, anon;
grant execute on function public.get_my_profile() to authenticated;

create or replace function public.update_order_status(p_order_id uuid, p_status public.order_status)
returns void language plpgsql security definer set search_path = public as $order$
declare v_order public.orders%rowtype;
begin
  if auth.uid() is null then raise exception 'Mila miditra aloha'; end if;
  select * into v_order from public.orders where id=p_order_id for update;
  if not found then raise exception 'Tsy hita ny kaomandy'; end if;
  if auth.uid() = v_order.seller_id then
    if v_order.status='requested' and p_status in ('accepted','declined') then null;
    elsif v_order.status='accepted' and p_status='completed' then null;
    else raise exception 'Tsy azo atao io fanovana sata io'; end if;
  elsif auth.uid() = v_order.buyer_id then
    if p_status <> 'cancelled' or v_order.status <> 'requested' then raise exception 'Tsy azo foanana intsony io kaomandy io'; end if;
  else raise exception 'Tsy manana alalana'; end if;
  update public.orders set status=p_status where id=p_order_id;
end; $order$;
revoke all on function public.update_order_status(uuid, public.order_status) from public, anon;
grant execute on function public.update_order_status(uuid, public.order_status) to authenticated;
