-- NAVORYN initial schema
-- Run this once in Supabase SQL Editor. It creates shared workspaces, leads and tasks.
create extension if not exists pgcrypto;

create table if not exists public.workspaces (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'My Workspace',
  owner_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now()
);

create table if not exists public.workspace_members (
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner','admin','member','viewer')),
  joined_at timestamptz not null default now(),
  primary key (workspace_id, user_id)
);

create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  name text not null,
  role text,
  company text,
  stage text not null default 'New lead',
  interest text not null default 'New',
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  workspace_id uuid not null references public.workspaces(id) on delete cascade,
  title text not null,
  assignee_name text,
  status text not null default 'To do',
  due_at timestamptz,
  created_by uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists workspace_members_user_idx on public.workspace_members(user_id);
create index if not exists leads_workspace_created_idx on public.leads(workspace_id, created_at desc);
create index if not exists tasks_workspace_created_idx on public.tasks(workspace_id, created_at desc);

-- Membership helper lives outside exposed schemas. It checks the current authenticated user.
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create or replace function private.is_workspace_member(target_workspace uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.workspace_members wm
    where wm.workspace_id = target_workspace
      and wm.user_id = (select auth.uid())
  );
$$;
revoke all on function private.is_workspace_member(uuid) from public, anon;
grant execute on function private.is_workspace_member(uuid) to authenticated;

alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.leads enable row level security;
alter table public.tasks enable row level security;

-- Workspaces: members can read; only owner creates; owner can update/delete.
create policy "Members can read workspaces" on public.workspaces
for select to authenticated using (private.is_workspace_member(id) or owner_id = (select auth.uid()));
create policy "Users can create their own workspace" on public.workspaces
for insert to authenticated with check (owner_id = (select auth.uid()));
create policy "Owners can update workspaces" on public.workspaces
for update to authenticated using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy "Owners can delete workspaces" on public.workspaces
for delete to authenticated using (owner_id = (select auth.uid()));

-- A user can see their own memberships and workspace members in workspaces they belong to.
create policy "Members can view workspace membership" on public.workspace_members
for select to authenticated using (user_id = (select auth.uid()) or private.is_workspace_member(workspace_id));
create policy "Users can join as themselves" on public.workspace_members
for insert to authenticated with check (user_id = (select auth.uid()) and exists (
  select 1 from public.workspaces w where w.id = workspace_id and w.owner_id = (select auth.uid())
));
create policy "Users can leave their own membership" on public.workspace_members
for delete to authenticated using (user_id = (select auth.uid()));

-- Workspace data: all members can collaborate on leads and tasks.
create policy "Workspace members read leads" on public.leads
for select to authenticated using (private.is_workspace_member(workspace_id));
create policy "Workspace members create leads" on public.leads
for insert to authenticated with check (private.is_workspace_member(workspace_id) and created_by = (select auth.uid()));
create policy "Workspace members update leads" on public.leads
for update to authenticated using (private.is_workspace_member(workspace_id))
with check (private.is_workspace_member(workspace_id));
create policy "Workspace members delete leads" on public.leads
for delete to authenticated using (private.is_workspace_member(workspace_id));

create policy "Workspace members read tasks" on public.tasks
for select to authenticated using (private.is_workspace_member(workspace_id));
create policy "Workspace members create tasks" on public.tasks
for insert to authenticated with check (private.is_workspace_member(workspace_id) and created_by = (select auth.uid()));
create policy "Workspace members update tasks" on public.tasks
for update to authenticated using (private.is_workspace_member(workspace_id))
with check (private.is_workspace_member(workspace_id));
create policy "Workspace members delete tasks" on public.tasks
for delete to authenticated using (private.is_workspace_member(workspace_id));

-- Enable Realtime for live collaboration. If already added, remove the duplicate entry manually.
do $$
begin
  alter publication supabase_realtime add table public.leads;
exception when duplicate_object then null;
end $$;
do $$
begin
  alter publication supabase_realtime add table public.tasks;
exception when duplicate_object then null;
end $$;

grant select, insert, update, delete on public.workspaces, public.workspace_members, public.leads, public.tasks to authenticated;
