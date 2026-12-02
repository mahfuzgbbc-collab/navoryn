-- NAVORYN collaborative planning schema
create extension if not exists pgcrypto;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;
grant usage on schema private to authenticated;

create table if not exists public.profiles(
 user_id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null default 'Partner',
 email text,
 created_at timestamptz not null default now()
);
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.profiles(user_id,full_name,email)
 values(new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1),'Partner'),new.email)
 on conflict(user_id) do update set full_name=excluded.full_name,email=excluded.email;
 return new;
end; $$;
drop trigger if exists on_auth_user_created_navoryn on auth.users;
create trigger on_auth_user_created_navoryn after insert or update on auth.users for each row execute function public.handle_new_user();
insert into public.profiles(user_id,full_name,email)
select id,coalesce(raw_user_meta_data->>'full_name',split_part(email,'@',1),'Partner'),email
from auth.users on conflict(user_id) do update set full_name=excluded.full_name,email=excluded.email;

create table if not exists public.workspaces(
 id uuid primary key default gen_random_uuid(),
 name text not null,
 description text not null default '',
 owner_id uuid not null references auth.users(id) on delete cascade,
 archived_at timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 updated_by uuid references auth.users(id)
);
-- Upgrade existing Navoryn installs created by the earlier CRM prototype.
alter table public.workspaces add column if not exists description text not null default '';
alter table public.workspaces add column if not exists archived_at timestamptz;
alter table public.workspaces add column if not exists updated_at timestamptz not null default now();
alter table public.workspaces add column if not exists updated_by uuid references auth.users(id);
create table if not exists public.workspace_members(
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 full_name text not null default 'Partner',
 joined_at timestamptz not null default now(),
 primary key(workspace_id,user_id)
);
alter table public.workspace_members add column if not exists full_name text not null default 'Partner';
update public.workspace_members wm set full_name=p.full_name
from public.profiles p where p.user_id=wm.user_id and (wm.full_name='Partner' or wm.full_name is null);
create table if not exists public.goals(
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 title text not null,
 description text not null default '',
 target_date date,
 status text not null default 'Not started' check(status in('Not started','In progress','Done')),
 created_by uuid not null references auth.users(id),
 creator_name text not null default 'Partner',
 updated_by uuid references auth.users(id),
 updated_by_name text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.notes(
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 title text not null default 'Untitled note',
 content_html text not null default '',
 is_pinned boolean not null default false,
 created_by uuid not null references auth.users(id),
 creator_name text not null default 'Partner',
 updated_by uuid references auth.users(id),
 updated_by_name text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.note_versions(
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 note_id uuid not null references public.notes(id) on delete cascade,
 content_html text not null,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now()
);
create table if not exists public.note_comments(
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 note_id uuid not null references public.notes(id) on delete cascade,
 selected_text text not null,
 body text not null,
 created_by uuid not null references auth.users(id),
 creator_name text not null default 'Partner',
 created_at timestamptz not null default now()
);
create table if not exists public.actions(
 id uuid primary key default gen_random_uuid(),
 workspace_id uuid not null references public.workspaces(id) on delete cascade,
 title text not null,
 notes text not null default '',
 assignee_id uuid references auth.users(id) on delete set null,
 due_date date,
 status text not null default 'To do' check(status in('To do','Doing','Done')),
 goal_id uuid references public.goals(id) on delete set null,
 created_by uuid not null references auth.users(id),
 creator_name text not null default 'Partner',
 updated_by uuid references auth.users(id),
 updated_by_name text,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.goals add column if not exists updated_by_name text;
alter table public.notes add column if not exists updated_by_name text;
alter table public.actions add column if not exists updated_by_name text;
create index if not exists workspace_members_user_idx on public.workspace_members(user_id);
create index if not exists goals_workspace_idx on public.goals(workspace_id,created_at desc);
create index if not exists notes_workspace_idx on public.notes(workspace_id,is_pinned desc,updated_at desc);
create index if not exists actions_workspace_due_idx on public.actions(workspace_id,due_date,status);

create or replace function private.is_workspace_member(target_workspace uuid)
returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.workspace_members wm where wm.workspace_id=target_workspace and wm.user_id=(select auth.uid()));
$$;
revoke all on function private.is_workspace_member(uuid) from public,anon;
grant execute on function private.is_workspace_member(uuid) to authenticated;

create or replace function public.touch_updated_at() returns trigger language plpgsql set search_path='' as 'begin new.updated_at=now(); return new; end;';
do $$ declare t text; begin
 foreach t in array array['workspaces','goals','notes','actions'] loop
  execute format('drop trigger if exists touch_updated_at on public.%I',t);
  execute format('create trigger touch_updated_at before update on public.%I for each row execute function public.touch_updated_at()',t);
 end loop;
end $$;

alter table public.profiles enable row level security;
alter table public.workspaces enable row level security;
alter table public.workspace_members enable row level security;
alter table public.goals enable row level security;
alter table public.notes enable row level security;
alter table public.note_versions enable row level security;
alter table public.note_comments enable row level security;
alter table public.actions enable row level security;

drop policy if exists "Profiles visible to signed in partners" on public.profiles;
create policy "Profiles visible to signed in partners" on public.profiles for select to authenticated using(exists(select 1 from public.workspace_members mine join public.workspace_members theirs on theirs.workspace_id=mine.workspace_id where mine.user_id=(select auth.uid()) and theirs.user_id=profiles.user_id) or user_id=(select auth.uid()));
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));

drop policy if exists "Members read workspaces" on public.workspaces;
create policy "Members read workspaces" on public.workspaces for select to authenticated using(private.is_workspace_member(id) or owner_id=(select auth.uid()));
drop policy if exists "Authenticated users create workspaces" on public.workspaces;
create policy "Authenticated users create workspaces" on public.workspaces for insert to authenticated with check(owner_id=(select auth.uid()));
drop policy if exists "All members update workspaces" on public.workspaces;
create policy "All members update workspaces" on public.workspaces for update to authenticated using(private.is_workspace_member(id)) with check(private.is_workspace_member(id));
drop policy if exists "All members delete workspaces" on public.workspaces;
create policy "All members delete workspaces" on public.workspaces for delete to authenticated using(private.is_workspace_member(id));

drop policy if exists "Members read workspace membership" on public.workspace_members;
create policy "Members read workspace membership" on public.workspace_members for select to authenticated using(private.is_workspace_member(workspace_id) or user_id=(select auth.uid()));
drop policy if exists "Workspace owner adds partners" on public.workspace_members;
create policy "Workspace owner adds partners" on public.workspace_members for insert to authenticated with check(exists(select 1 from public.workspaces w where w.id=workspace_id and w.owner_id=(select auth.uid())) or (user_id=(select auth.uid()) and exists(select 1 from public.workspaces w where w.id=workspace_id and w.owner_id=(select auth.uid()))));
drop policy if exists "All members manage membership" on public.workspace_members;
create policy "All members manage membership" on public.workspace_members for delete to authenticated using(private.is_workspace_member(workspace_id));

do $$ declare t text; begin
 foreach t in array array['goals','notes','actions'] loop
  execute format('drop policy if exists "Members select %1$s" on public.%1$I',t);
  execute format('create policy "Members select %1$s" on public.%1$I for select to authenticated using(private.is_workspace_member(workspace_id))',t);
  execute format('drop policy if exists "Members insert %1$s" on public.%1$I',t);
  execute format('create policy "Members insert %1$s" on public.%1$I for insert to authenticated with check(private.is_workspace_member(workspace_id) and created_by=(select auth.uid()))',t);
  execute format('drop policy if exists "Members update %1$s" on public.%1$I',t);
  execute format('create policy "Members update %1$s" on public.%1$I for update to authenticated using(private.is_workspace_member(workspace_id)) with check(private.is_workspace_member(workspace_id))',t);
  execute format('drop policy if exists "Members delete %1$s" on public.%1$I',t);
  execute format('create policy "Members delete %1$s" on public.%1$I for delete to authenticated using(private.is_workspace_member(workspace_id))',t);
 end loop;
end $$;

drop policy if exists "Members select note versions" on public.note_versions;
create policy "Members select note versions" on public.note_versions for select to authenticated using(private.is_workspace_member(workspace_id));
drop policy if exists "Members create note versions" on public.note_versions;
create policy "Members create note versions" on public.note_versions for insert to authenticated with check(private.is_workspace_member(workspace_id) and created_by=(select auth.uid()));
drop policy if exists "Members delete note versions" on public.note_versions;
create policy "Members delete note versions" on public.note_versions for delete to authenticated using(private.is_workspace_member(workspace_id));
drop policy if exists "Members select note comments" on public.note_comments;
create policy "Members select note comments" on public.note_comments for select to authenticated using(private.is_workspace_member(workspace_id));
drop policy if exists "Members create note comments" on public.note_comments;
create policy "Members create note comments" on public.note_comments for insert to authenticated with check(private.is_workspace_member(workspace_id) and created_by=(select auth.uid()));
drop policy if exists "Members delete note comments" on public.note_comments;
create policy "Members delete note comments" on public.note_comments for delete to authenticated using(private.is_workspace_member(workspace_id));


-- Keep every idea workspace limited to the three founding partners.
create or replace function public.enforce_three_workspace_partners()
returns trigger language plpgsql set search_path='' as 'declare member_count integer; begin
 select count(*) into member_count from public.workspace_members where workspace_id=new.workspace_id;
 if member_count >= 3 then raise exception ''A Navoryn workspace supports exactly three partners.''; end if;
 return new;
end;';
drop trigger if exists enforce_three_workspace_partners on public.workspace_members;
create trigger enforce_three_workspace_partners before insert on public.workspace_members for each row execute function public.enforce_three_workspace_partners();

-- Add an already-registered partner to a workspace by email.
create or replace function private.add_workspace_partner(target_workspace uuid, partner_email text)
returns void language plpgsql security definer set search_path='' as 'declare partner_id uuid; partner_name text;
begin
 if not exists(select 1 from public.workspace_members where workspace_id=target_workspace and user_id=(select auth.uid())) then
  raise exception ''Only an existing workspace partner can add another partner.'';
 end if;
 select user_id,full_name into partner_id,partner_name from public.profiles where lower(email)=lower(partner_email) limit 1;
 if partner_id is null then raise exception ''No Navoryn account found for that email. Ask the partner to create an account first.''; end if;
 if exists(select 1 from public.workspace_members mine where mine.user_id=(select auth.uid()) and not exists(select 1 from public.workspace_members existing where existing.workspace_id=mine.workspace_id and existing.user_id=partner_id) and (select count(*) from public.workspace_members counted where counted.workspace_id=mine.workspace_id)>=3) then
  raise exception ''At least one of your workspaces already has three different partners.'';
 end if;
 insert into public.workspace_members(workspace_id,user_id,full_name)
 select mine.workspace_id,partner_id,coalesce(partner_name,''Partner'')
 from public.workspace_members mine
 where mine.user_id=(select auth.uid())
 and not exists(select 1 from public.workspace_members existing where existing.workspace_id=mine.workspace_id and existing.user_id=partner_id)
 on conflict(workspace_id,user_id) do nothing;
end;';
revoke all on function private.add_workspace_partner(uuid,text) from public,anon;
grant execute on function private.add_workspace_partner(uuid,text) to authenticated;

create or replace function public.add_workspace_partner(target_workspace uuid, partner_email text)
returns void language sql security invoker set search_path='' as 'select private.add_workspace_partner($1,$2);';
revoke all on function public.add_workspace_partner(uuid,text) from public,anon;
grant execute on function public.add_workspace_partner(uuid,text) to authenticated;

revoke all on function public.handle_new_user() from public,anon,authenticated;
revoke all on function public.touch_updated_at() from public,anon,authenticated;
revoke all on function public.enforce_three_workspace_partners() from public,anon,authenticated;
revoke all on function public.add_workspace_partner(uuid,text) from public,anon;
grant execute on function public.add_workspace_partner(uuid,text) to authenticated;


-- Private Realtime topics: only authenticated members of the note's workspace
-- may receive or send live document and presence events.
drop policy if exists "Navoryn partners receive note collaboration" on realtime.messages;
create policy "Navoryn partners receive note collaboration"
on realtime.messages for select to authenticated
using (
  realtime.messages.extension in ('broadcast','presence')
  and exists (
    select 1 from public.notes n
    where n.id::text=split_part(realtime.topic(),':',2)
      and private.is_workspace_member(n.workspace_id)
  )
);
drop policy if exists "Navoryn partners send note collaboration" on realtime.messages;
create policy "Navoryn partners send note collaboration"
on realtime.messages for insert to authenticated
with check (
  realtime.messages.extension in ('broadcast','presence')
  and exists (
    select 1 from public.notes n
    where n.id::text=split_part(realtime.topic(),':',2)
      and private.is_workspace_member(n.workspace_id)
  )
);

grant select,insert,update,delete on public.profiles,public.workspaces,public.workspace_members,public.goals,public.notes,public.note_versions,public.note_comments,public.actions to authenticated;

do $$ declare t text; begin
 foreach t in array array['goals','notes','actions','workspace_members','note_comments','note_versions'] loop
  begin execute format('alter publication supabase_realtime add table public.%I',t);
  exception when duplicate_object then null; when undefined_object then null; end;
 end loop;
end $$;

-- Private three-partner access model. Add the third approved email after it is confirmed.
create table if not exists private.navoryn_partner_allowlist(email text primary key,user_id uuid unique references auth.users(id) on delete set null,created_at timestamptz not null default now());
revoke all on private.navoryn_partner_allowlist from public,anon,authenticated;
insert into private.navoryn_partner_allowlist(email,user_id) values
('mahfuz.gbbc@gmail.com',(select id from auth.users where lower(email)='mahfuz.gbbc@gmail.com' limit 1)),
('infographia01@gmail.com',(select id from auth.users where lower(email)='infographia01@gmail.com' limit 1))
on conflict(email) do update set user_id=coalesce(excluded.user_id,private.navoryn_partner_allowlist.user_id);
create or replace function private.enforce_navoryn_three_partner_limit() returns trigger language plpgsql set search_path='' as $$ begin perform pg_advisory_xact_lock(hashtext('navoryn_partner_allowlist_limit')); if (select count(*) from private.navoryn_partner_allowlist where email<>coalesce(new.email,''))>=3 then raise exception 'Navoryn is limited to three approved partner accounts.'; end if; return new; end; $$;
revoke all on function private.enforce_navoryn_three_partner_limit() from public,anon,authenticated;
drop trigger if exists navoryn_partner_allowlist_limit on private.navoryn_partner_allowlist;
create trigger navoryn_partner_allowlist_limit before insert or update of email on private.navoryn_partner_allowlist for each row execute function private.enforce_navoryn_three_partner_limit();
create or replace function private.is_navoryn_partner() returns boolean language sql stable security definer set search_path='' as $$ select exists(select 1 from private.navoryn_partner_allowlist a join auth.users u on u.id=(select auth.uid()) where lower(a.email)=lower(u.email) or a.user_id=(select auth.uid())); $$;
revoke all on function private.is_navoryn_partner() from public,anon;
grant execute on function private.is_navoryn_partner() to authenticated;
create or replace function public.navoryn_access_status() returns boolean language sql stable security invoker set search_path='' as 'select private.is_navoryn_partner();';
revoke all on function public.navoryn_access_status() from public,anon;
grant execute on function public.navoryn_access_status() to authenticated;
create or replace function public.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.profiles(user_id,full_name,email) values(new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1),'Partner'),new.email)
 on conflict(user_id) do update set full_name=excluded.full_name,email=excluded.email;
 update private.navoryn_partner_allowlist set user_id=new.id where lower(email)=lower(new.email);
 if exists(select 1 from private.navoryn_partner_allowlist where user_id=new.id) then
  insert into public.workspace_members(workspace_id,user_id,full_name) select w.id,new.id,coalesce(new.raw_user_meta_data->>'full_name',split_part(new.email,'@',1),'Partner') from public.workspaces w on conflict(workspace_id,user_id) do nothing;
 end if;
 return new;
end; $$;
revoke all on function public.handle_new_user() from public,anon,authenticated;
create or replace function private.populate_navoryn_workspace_members() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.workspace_members(workspace_id,user_id,full_name)
 select new.id,u.id,coalesce(p.full_name,split_part(u.email,'@',1),'Partner') from private.navoryn_partner_allowlist a join auth.users u on lower(u.email)=lower(a.email) left join public.profiles p on p.user_id=u.id
 on conflict(workspace_id,user_id) do nothing;
 return new;
end; $$;
revoke all on function private.populate_navoryn_workspace_members() from public,anon,authenticated;
drop trigger if exists navoryn_auto_add_approved_partners on public.workspaces;
create trigger navoryn_auto_add_approved_partners after insert on public.workspaces for each row execute function private.populate_navoryn_workspace_members();
create or replace function private.add_workspace_partner(target_workspace uuid,partner_email text) returns void language plpgsql security definer set search_path='' as $$
declare partner_id uuid; partner_name text;
begin
 if not private.is_navoryn_partner() then raise exception 'This account is not authorized for Navoryn.'; end if;
 select u.id,coalesce(p.full_name,'Partner') into partner_id,partner_name from auth.users u join private.navoryn_partner_allowlist a on lower(a.email)=lower(u.email) left join public.profiles p on p.user_id=u.id where lower(u.email)=lower(partner_email) limit 1;
 if partner_id is null then raise exception 'That email is not one of the three approved Navoryn partner accounts.'; end if;
 insert into public.workspace_members(workspace_id,user_id,full_name) select w.id,partner_id,partner_name from public.workspaces w on conflict(workspace_id,user_id) do nothing;
end; $$;
revoke all on function private.add_workspace_partner(uuid,text) from public,anon;
grant execute on function private.add_workspace_partner(uuid,text) to authenticated;
create or replace function public.add_workspace_partner(target_workspace uuid,partner_email text) returns void language sql security invoker set search_path='' as 'select private.add_workspace_partner($1,$2);';
revoke all on function public.add_workspace_partner(uuid,text) from public,anon;
grant execute on function public.add_workspace_partner(uuid,text) to authenticated;
drop policy if exists "Profiles visible to signed in partners" on public.profiles;
create policy "Profiles visible to signed in partners" on public.profiles for select to authenticated using(private.is_navoryn_partner() and (user_id=(select auth.uid()) or exists(select 1 from public.workspace_members mine join public.workspace_members theirs on theirs.workspace_id=mine.workspace_id where mine.user_id=(select auth.uid()) and theirs.user_id=profiles.user_id)));
drop policy if exists "Users update own profile" on public.profiles;
create policy "Users update own profile" on public.profiles for update to authenticated using(private.is_navoryn_partner() and user_id=(select auth.uid())) with check(private.is_navoryn_partner() and user_id=(select auth.uid()));
drop policy if exists "Members read workspaces" on public.workspaces;
create policy "Members read workspaces" on public.workspaces for select to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(id));
drop policy if exists "Authenticated users create workspaces" on public.workspaces;
create policy "Only approved partners create workspaces" on public.workspaces for insert to authenticated with check(private.is_navoryn_partner() and owner_id=(select auth.uid()));
drop policy if exists "All members update workspaces" on public.workspaces;
create policy "All members update workspaces" on public.workspaces for update to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(id)) with check(private.is_navoryn_partner() and private.is_workspace_member(id));
drop policy if exists "All members delete workspaces" on public.workspaces;
create policy "All members delete workspaces" on public.workspaces for delete to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(id));
drop policy if exists "Members read workspace membership" on public.workspace_members;
create policy "Members read workspace membership" on public.workspace_members for select to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
drop policy if exists "Workspace owner adds partners" on public.workspace_members;
create policy "Approved partners add approved memberships" on public.workspace_members for insert to authenticated with check(private.is_navoryn_partner() and exists(select 1 from private.navoryn_partner_allowlist a where a.user_id=workspace_members.user_id));
drop policy if exists "All members manage membership" on public.workspace_members;
create policy "Partners manage membership" on public.workspace_members for delete to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
do $$ declare t text; begin foreach t in array array['goals','notes','actions'] loop
 execute format('drop policy if exists "Members select %1$s" on public.%1$I',t);
 execute format('create policy "Members select %1$s" on public.%1$I for select to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id))',t);
 execute format('drop policy if exists "Members insert %1$s" on public.%1$I',t);
 execute format('create policy "Members insert %1$s" on public.%1$I for insert to authenticated with check(private.is_navoryn_partner() and private.is_workspace_member(workspace_id) and created_by=(select auth.uid()))',t);
 execute format('drop policy if exists "Members update %1$s" on public.%1$I',t);
 execute format('create policy "Members update %1$s" on public.%1$I for update to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id)) with check(private.is_navoryn_partner() and private.is_workspace_member(workspace_id))',t);
 execute format('drop policy if exists "Members delete %1$s" on public.%1$I',t);
 execute format('create policy "Members delete %1$s" on public.%1$I for delete to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id))',t);
end loop; end $$;
drop policy if exists "Members select note versions" on public.note_versions;
create policy "Members select note versions" on public.note_versions for select to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
drop policy if exists "Members create note versions" on public.note_versions;
create policy "Members create note versions" on public.note_versions for insert to authenticated with check(private.is_navoryn_partner() and private.is_workspace_member(workspace_id) and created_by=(select auth.uid()));
drop policy if exists "Members delete note versions" on public.note_versions;
create policy "Members delete note versions" on public.note_versions for delete to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
drop policy if exists "Members select note comments" on public.note_comments;
create policy "Members select note comments" on public.note_comments for select to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
drop policy if exists "Members create note comments" on public.note_comments;
create policy "Members create note comments" on public.note_comments for insert to authenticated with check(private.is_navoryn_partner() and private.is_workspace_member(workspace_id) and created_by=(select auth.uid()));
drop policy if exists "Members delete note comments" on public.note_comments;
create policy "Members delete note comments" on public.note_comments for delete to authenticated using(private.is_navoryn_partner() and private.is_workspace_member(workspace_id));
drop policy if exists "Navoryn partners receive note collaboration" on realtime.messages;
create policy "Navoryn partners receive note collaboration" on realtime.messages for select to authenticated using(realtime.messages.extension in ('broadcast','presence') and private.is_navoryn_partner() and exists(select 1 from public.notes n where n.id::text=split_part(realtime.topic(),':',2) and private.is_workspace_member(n.workspace_id)));
drop policy if exists "Navoryn partners send note collaboration" on realtime.messages;
create policy "Navoryn partners send note collaboration" on realtime.messages for insert to authenticated with check(realtime.messages.extension in ('broadcast','presence') and private.is_navoryn_partner() and exists(select 1 from public.notes n where n.id::text=split_part(realtime.topic(),':',2) and private.is_workspace_member(n.workspace_id)));

-- Membership rows are maintained by the trusted auth/workspace triggers; partners cannot remove one another.
drop policy if exists "Partners manage membership" on public.workspace_members;
