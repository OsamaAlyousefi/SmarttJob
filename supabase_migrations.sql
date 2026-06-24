-- ────────────────────────────────────────────────────────────────
-- Run this in your Supabase dashboard's SQL editor (one-time setup).
-- ────────────────────────────────────────────────────────────────

-- Profiles row (one per auth.users entry). The Flutter app reads
-- full_name/email/title/location/avatar_url for the Home greeting and
-- profile screen, and writes cv_url/cv_text/cv_score/cv_ats_score/
-- cv_last_analyzed_at as the latest CV is analyzed. If this table is
-- missing the writes silently no-op (see SupabaseService.updateProfileCvFields).
create table if not exists profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  title text,
  location text,
  avatar_url text,
  cv_url text,
  cv_text text,
  cv_score numeric,
  cv_ats_score numeric,
  cv_last_analyzed_at timestamp with time zone,
  updated_at timestamp with time zone default now()
);

alter table profiles enable row level security;

create policy "profiles own row" on profiles
  for all using (auth.uid() = id) with check (auth.uid() = id);

-- Applications + saved jobs (one row per user/job_id pair).
create table if not exists applications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  job_id text not null,
  job_title text,
  company text,
  logo_label text,
  location text,
  status text not null default 'pending',
  match_score numeric,
  apply_url text,
  job_snapshot jsonb,
  applied_at timestamp with time zone default now(),
  updated_at timestamp with time zone default now(),
  unique (user_id, job_id)
);

alter table applications enable row level security;

create policy "applications own rows" on applications
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);


-- CV files storage tracking
create table if not exists cv_files (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  file_url text not null,
  file_name text not null,
  uploaded_at timestamp with time zone default now(),
  is_active boolean default true
);

-- CV structured data
create table if not exists cv_data (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  first_name text,
  last_name text,
  email text,
  phone text,
  linkedin text,
  github_portfolio text,
  professional_summary text,
  skills text[],
  experience jsonb,
  education jsonb,
  projects jsonb,
  volunteer jsonb,
  selected_template text default 'classic',
  accent_color text default '#5B9A8B',
  section_order text[] default
      array['contact','summary','skills','experience','education','projects','volunteer'],
  created_at timestamp with time zone default now(),
  updated_at timestamp with time zone default now()
);

-- CV analysis results
create table if not exists cv_analysis (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references auth.users(id) on delete cascade,
  cv_data_id uuid references cv_data(id) on delete cascade,
  overall_score integer,
  ats_score integer,
  match_score integer,
  keyword_score integer,
  analysis_details jsonb,
  issues jsonb,
  suggestions jsonb,
  missing_keywords text[],
  found_keywords text[],
  analyzed_at timestamp with time zone default now()
);

-- RLS — each user only sees their own rows
alter table cv_files enable row level security;
alter table cv_data enable row level security;
alter table cv_analysis enable row level security;

create policy "cv_files own rows"  on cv_files     for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "cv_data own rows"   on cv_data      for all using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "cv_analysis own rows" on cv_analysis for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Storage bucket for CV uploads
insert into storage.buckets (id, name, public)
values ('cv-uploads', 'cv-uploads', false)
on conflict (id) do nothing;

-- Storage RLS — users can upload/read only their own prefix ({userId}/...)
create policy "own cv uploads insert" on storage.objects
  for insert with check (
    bucket_id = 'cv-uploads'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "own cv uploads read" on storage.objects
  for select using (
    bucket_id = 'cv-uploads'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "own cv uploads update" on storage.objects
  for update using (
    bucket_id = 'cv-uploads'
    and (storage.foldername(name))[1] = auth.uid()::text
  );

create policy "own cv uploads delete" on storage.objects
  for delete using (
    bucket_id = 'cv-uploads'
    and (storage.foldername(name))[1] = auth.uid()::text
  );
