drop policy if exists "admin manages categories" on public.categories;
create policy "admin inserts categories" on public.categories for insert to authenticated
with check ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
create policy "admin updates categories" on public.categories for update to authenticated
using ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)))
with check ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
create policy "admin deletes categories" on public.categories for delete to authenticated
using ((select coalesce(((select auth.jwt())->'app_metadata'->>'role')='admin',false)));
