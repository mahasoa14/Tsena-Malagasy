-- Marketplace security and image storage hardening
create or replace view public.public_profiles with (security_invoker = true) as
select id, full_name, city, avatar_url, role, created_at from public.profiles;

drop policy if exists "users read own profile and admins read all" on public.profiles;
create policy "users and public see seller profiles" on public.profiles for select to anon, authenticated
using (role='seller' or id=(select auth.uid()) or (select coalesce((auth.jwt()->'app_metadata'->>'role')='admin',false)));
revoke all on public.profiles from anon, authenticated;
grant select(id,full_name,city,avatar_url,role,created_at) on public.profiles to anon, authenticated;
grant update(full_name,phone,city,avatar_url) on public.profiles to authenticated;

revoke all on function public.become_seller() from public, anon;
grant execute on function public.become_seller() to authenticated;
revoke all on function public.update_order_status(uuid, public.order_status) from public, anon;
grant execute on function public.update_order_status(uuid, public.order_status) to authenticated;

drop policy if exists "seller manages own listing images" on public.listing_images;
create policy "seller inserts own listing images" on public.listing_images for insert to authenticated
with check (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())));
create policy "seller updates own listing images" on public.listing_images for update to authenticated
using (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())))
with check (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())));
create policy "seller deletes own listing images" on public.listing_images for delete to authenticated
using (exists(select 1 from public.listings l where l.id=listing_id and l.seller_id=(select auth.uid())));

insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('listing-photos','listing-photos',true,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=true,file_size_limit=5242880,allowed_mime_types=array['image/jpeg','image/png','image/webp'];
drop policy if exists "Public can view listing photos" on storage.objects;
create policy "Public can view listing photos" on storage.objects for select to anon, authenticated using (bucket_id='listing-photos');
drop policy if exists "Sellers upload own listing photos" on storage.objects;
create policy "Sellers upload own listing photos" on storage.objects for insert to authenticated
with check (bucket_id='listing-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "Sellers update own listing photos" on storage.objects;
create policy "Sellers update own listing photos" on storage.objects for update to authenticated
using (bucket_id='listing-photos' and (storage.foldername(name))[1]=(select auth.uid())::text)
with check (bucket_id='listing-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
drop policy if exists "Sellers delete own listing photos" on storage.objects;
create policy "Sellers delete own listing photos" on storage.objects for delete to authenticated
using (bucket_id='listing-photos' and (storage.foldername(name))[1]=(select auth.uid())::text);
