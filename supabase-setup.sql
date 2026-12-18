-- Antes de ejecutar: activa Authentication > Sign-In / Providers > Anonymous Sign-Ins.
-- Después ejecuta todo este archivo una vez desde el SQL Editor de Supabase.

create table if not exists public.cena_guests (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  age integer,
  bio text not null default '',
  tags text[] not null default '{}',
  photo text not null default '',
  updated_at timestamptz not null default now(),
  constraint cena_guests_age_check check (age is null or age between 18 and 99)
);

create table if not exists public.cena_votes (
  voter_id uuid not null references auth.users(id) on delete cascade,
  guest_id uuid not null references public.cena_guests(id) on delete cascade,
  liked boolean not null,
  updated_at timestamptz not null default now(),
  primary key (voter_id, guest_id),
  constraint cena_votes_not_self_check check (voter_id <> guest_id)
);

alter table public.cena_guests enable row level security;
alter table public.cena_votes enable row level security;

grant select on public.cena_guests to anon, authenticated;
grant insert, update, delete on public.cena_guests to authenticated;
grant select, insert, update, delete on public.cena_votes to authenticated;

drop policy if exists "Public can manage cena guests" on public.cena_guests;
drop policy if exists "Guests are public" on public.cena_guests;
create policy "Guests are public"
  on public.cena_guests for select to anon, authenticated using (true);
drop policy if exists "Users create their own guest profile" on public.cena_guests;
create policy "Users create their own guest profile"
  on public.cena_guests for insert to authenticated
  with check (id = (select auth.uid()));
drop policy if exists "Users update their own guest profile" on public.cena_guests;
create policy "Users update their own guest profile"
  on public.cena_guests for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));
drop policy if exists "Users delete their own guest profile" on public.cena_guests;
create policy "Users delete their own guest profile"
  on public.cena_guests for delete to authenticated
  using (id = (select auth.uid()));

drop policy if exists "Public can manage cena votes" on public.cena_votes;
drop policy if exists "Users can see their votes and likes received" on public.cena_votes;
create policy "Users can see their votes and likes received"
  on public.cena_votes for select to authenticated
  using (
    voter_id = (select auth.uid())
    or (liked and guest_id = (select auth.uid()))
  );
drop policy if exists "Users cast their own votes" on public.cena_votes;
create policy "Users cast their own votes"
  on public.cena_votes for insert to authenticated
  with check (voter_id = (select auth.uid()));
drop policy if exists "Users update their own votes" on public.cena_votes;
create policy "Users update their own votes"
  on public.cena_votes for update to authenticated
  using (voter_id = (select auth.uid()))
  with check (voter_id = (select auth.uid()));
drop policy if exists "Users delete their own votes" on public.cena_votes;
create policy "Users delete their own votes"
  on public.cena_votes for delete to authenticated
  using (voter_id = (select auth.uid()));

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'cena-photos',
  'cena-photos',
  true,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif']
)
on conflict (id) do update
set public = excluded.public,
    file_size_limit = excluded.file_size_limit,
    allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists "Public can view cena photos" on storage.objects;
create policy "Public can view cena photos"
  on storage.objects for select to anon, authenticated
  using (bucket_id = 'cena-photos');

drop policy if exists "Public can upload cena photos" on storage.objects;
create policy "Public can upload cena photos"
  on storage.objects for insert to authenticated
  with check (
    bucket_id = 'cena-photos'
    and (storage.foldername(name))[1] = (select auth.uid()::text)
  );

drop policy if exists "Public can update cena photos" on storage.objects;
create policy "Public can update cena photos"
  on storage.objects for update to authenticated
  using (bucket_id = 'cena-photos' and (storage.foldername(name))[1] = (select auth.uid()::text))
  with check (bucket_id = 'cena-photos' and (storage.foldername(name))[1] = (select auth.uid()::text));

drop policy if exists "Public can delete cena photos" on storage.objects;
create policy "Public can delete cena photos"
  on storage.objects for delete to authenticated
  using (bucket_id = 'cena-photos' and (storage.foldername(name))[1] = (select auth.uid()::text));
