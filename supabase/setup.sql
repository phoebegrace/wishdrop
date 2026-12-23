-- Wishdrop backend. Paste this whole file into Supabase > SQL Editor and press Run.
-- Also turn on: Authentication > Sign In / Providers > Anonymous sign-ins.

create table if not exists public.wishlists (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  category text not null check (char_length(category) <= 30),
  story text not null default '' check (char_length(story) <= 280),
  items jsonb not null default '[]' check (jsonb_typeof(items) = 'array' and jsonb_array_length(items) between 1 and 8 and octet_length(items::text) < 6000),
  qrs jsonb not null default '[]' check (jsonb_typeof(qrs) = 'array' and jsonb_array_length(qrs) <= 3 and octet_length(qrs::text) < 1500),
  link text check (link is null or (link ~ '^https://' and char_length(link) <= 300)),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.gifts (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  wishlist_id uuid not null references public.wishlists(user_id) on delete cascade,
  items jsonb not null default '[]' check (jsonb_typeof(items) = 'array' and octet_length(items::text) < 600),
  created_at timestamptz not null default now(),
  primary key (user_id, wishlist_id)
);

create table if not exists public.reports (
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  wishlist_id uuid not null references public.wishlists(user_id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, wishlist_id)
);

alter table public.wishlists enable row level security;
alter table public.gifts enable row level security;
alter table public.reports enable row level security;

-- Everyone can read the board. Each visitor can only write their own rows.
create policy "wishlists read" on public.wishlists for select using (true);
create policy "wishlists insert own" on public.wishlists for insert to authenticated with check (user_id = auth.uid());
create policy "wishlists update own" on public.wishlists for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "wishlists delete own" on public.wishlists for delete to authenticated using (user_id = auth.uid());

create policy "gifts read" on public.gifts for select using (true);
create policy "gifts insert own" on public.gifts for insert to authenticated with check (user_id = auth.uid() and wishlist_id <> auth.uid());
create policy "gifts update own" on public.gifts for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "gifts delete own" on public.gifts for delete to authenticated using (user_id = auth.uid());

-- Reports are write-only for visitors. You read them in the Supabase dashboard.
create policy "reports insert own" on public.reports for insert to authenticated with check (user_id = auth.uid());

-- Public bucket for payment QR images: 2 MB limit, images only, each visitor uploads into their own folder.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('qr', 'qr', true, 2097152, array['image/png','image/jpeg','image/webp'])
on conflict (id) do nothing;

create policy "qr upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'qr' and (storage.foldername(name))[1] = auth.uid()::text);

-- Moderation: tickets with the most reports first.
create or replace view public.reported_tickets with (security_invoker = true) as
  select w.user_id, w.name, w.story, count(r.*) as reports
  from public.wishlists w join public.reports r on r.wishlist_id = w.user_id
  group by w.user_id, w.name, w.story order by reports desc;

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
