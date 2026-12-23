-- Wishdrop update. Paste this whole file into Supabase > SQL Editor and press Run. Safe to run more than once.

-- Scam control: a wishlist reported by 3 different visitors (2 for Health) disappears from the board.
-- Its owner can still see it. To restore one, delete its rows from the reports table.
create or replace function public.report_count(w uuid) returns int
  language sql stable security definer set search_path = public
  as $$ select count(*)::int from public.reports where wishlist_id = w $$;

drop policy if exists "wishlists read" on public.wishlists;
create policy "wishlists read" on public.wishlists for select using (
  user_id = auth.uid()
  or public.report_count(user_id) < case when category = 'Health' then 2 else 3 end
);
