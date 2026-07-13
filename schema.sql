-- ============================================================
-- FightIQ — Supabase Schema (Version 1: Boxing only)
-- Run this once in Supabase Dashboard → SQL Editor → New Query
-- ============================================================

-- Extension needed for UUID generation
create extension if not exists "pgcrypto";

-- ------------------------------------------------------------
-- PROFILES
-- One row per user, linked 1:1 to auth.users
-- ------------------------------------------------------------
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  username text unique,
  avatar_url text,
  age int,
  height_cm numeric,
  weight_kg numeric,
  weight_division text,
  stance text check (stance in ('orthodox', 'southpaw')),
  experience_level text check (experience_level in ('beginner','intermediate','advanced','elite','professional')),
  country text,
  role text not null default 'user' check (role in ('user','admin')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "Users can view their own profile"
  on public.profiles for select using (auth.uid() = id);

create policy "Users can update their own profile"
  on public.profiles for update using (auth.uid() = id);

create policy "Users can insert their own profile"
  on public.profiles for insert with check (auth.uid() = id);

-- Admins can view all profiles
create policy "Admins can view all profiles"
  on public.profiles for select using (
    exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  );

-- Auto-create a profile row whenever a new auth user signs up
create function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, username)
  values (new.id, split_part(new.email, '@', 1));
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- ------------------------------------------------------------
-- ANALYSES
-- One row per uploaded video / AI report
-- ------------------------------------------------------------
create table public.analyses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  sport text not null default 'boxing', -- future-proofing for other sports
  video_url text not null,
  video_duration_seconds numeric,
  status text not null default 'processing' check (status in ('processing','complete','failed')),
  overall_score numeric,           -- 0-100
  overall_grade text,              -- A+, A, B+, etc.
  skill_level text,                -- Beginner/Intermediate/Advanced/Elite/Professional
  strengths jsonb default '[]',       -- array of strings
  weaknesses jsonb default '[]',      -- array of strings
  coaching_tips jsonb default '[]',   -- array of strings
  training_plan jsonb default '[]',   -- array of {day, focus, description}
  pose_data_url text,              -- storage path to raw extracted pose JSON (optional, for reprocessing)
  created_at timestamptz not null default now()
);

alter table public.analyses enable row level security;

create policy "Users can view their own analyses"
  on public.analyses for select using (auth.uid() = user_id);

create policy "Users can insert their own analyses"
  on public.analyses for insert with check (auth.uid() = user_id);

create policy "Users can update their own analyses"
  on public.analyses for update using (auth.uid() = user_id);

create policy "Admins can view all analyses"
  on public.analyses for select using (
    exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'admin')
  );

-- ------------------------------------------------------------
-- ANALYSIS SCORES
-- One row per individual metric (Stance, Guard, Footwork, etc.) per analysis
-- Normalized so new metrics/sports can be added without schema changes
-- ------------------------------------------------------------
create table public.analysis_scores (
  id uuid primary key default gen_random_uuid(),
  analysis_id uuid not null references public.analyses(id) on delete cascade,
  metric_key text not null,     -- e.g. 'stance', 'guard', 'footwork'
  metric_label text not null,   -- e.g. 'Stance'
  score numeric not null,       -- 0-100
  explanation text
);

alter table public.analysis_scores enable row level security;

create policy "Users can view scores for their own analyses"
  on public.analysis_scores for select using (
    exists (select 1 from public.analyses a where a.id = analysis_id and a.user_id = auth.uid())
  );

create policy "Users can insert scores for their own analyses"
  on public.analysis_scores for insert with check (
    exists (select 1 from public.analyses a where a.id = analysis_id and a.user_id = auth.uid())
  );

-- ------------------------------------------------------------
-- NOTIFICATIONS
-- ------------------------------------------------------------
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  type text not null check (type in ('analysis_complete','weekly_progress','training_reminder','personal_best')),
  message text not null,
  read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.notifications enable row level security;

create policy "Users can view their own notifications"
  on public.notifications for select using (auth.uid() = user_id);

create policy "Users can update their own notifications"
  on public.notifications for update using (auth.uid() = user_id);

-- ------------------------------------------------------------
-- STORAGE BUCKETS
-- Run separately or via Dashboard → Storage → New Bucket
-- ------------------------------------------------------------
insert into storage.buckets (id, name, public)
values ('training-videos', 'training-videos', false)
on conflict (id) do nothing;

insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do nothing;

create policy "Users can upload their own videos"
  on storage.objects for insert
  with check (bucket_id = 'training-videos' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "Users can view their own videos"
  on storage.objects for select
  using (bucket_id = 'training-videos' and auth.uid()::text = (storage.foldername(name))[1]);

create policy "Anyone can view avatars"
  on storage.objects for select using (bucket_id = 'avatars');

create policy "Users can upload their own avatar"
  on storage.objects for insert
  with check (bucket_id = 'avatars' and auth.uid()::text = (storage.foldername(name))[1]);
