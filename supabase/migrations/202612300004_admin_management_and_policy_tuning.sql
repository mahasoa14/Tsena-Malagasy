-- Admin category/report management and RLS performance tuning
drop policy if exists "seller reads own listings and public active listings" on public.listings;
create policy "seller reads own listings and public active listings" on public.listings for select to anon, authenticated
using (status='active' or seller_id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
drop policy if exists "seller updates own listings" on public.listings;
create policy "seller updates own listings" on public.listings for update to authenticated
using (seller_id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)))
with check (seller_id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
drop policy if exists "order participants read" on public.orders;
create policy "order participants read" on public.orders for select to authenticated
using (buyer_id=(select auth.uid()) or seller_id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
drop policy if exists "users and public see seller profiles" on public.profiles;
create policy "users and public see seller profiles" on public.profiles for select to anon, authenticated
using (role='seller' or id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
drop policy if exists "reporter reads own reports" on public.reports;
create policy "reporter reads own reports" on public.reports for select to authenticated
using (reporter_id=(select auth.uid()) or (select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
create policy "admin updates reports" on public.reports for update to authenticated
using ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)))
with check ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
grant update(status) on public.reports to authenticated;
drop policy if exists "admin reads audit log" on public.admin_audit_log;
create policy "admin reads audit log" on public.admin_audit_log for select to authenticated
using ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
create policy "admin manages categories" on public.categories for all to authenticated
using ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)))
with check ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
grant insert, update, delete on public.categories to authenticated;
