-- Shedness Launcher: Friends, Direct Chat, Media Sharing, 1-Click Modpack Sharing & System Bot
-- Run this migration once (or re-run anytime) in your Supabase SQL Editor (Project -> SQL Editor).

-- 0. System bot constant ID
create or replace function public.shedness_bot_id()
returns uuid
language sql
immutable
as $$
    select '00000000-0000-0000-0000-000000000001'::uuid;
$$;

-- 1. Presence, avatar & ban reason columns on profiles + strict RLS hardening
alter table public.profiles
    add column if not exists last_seen_at timestamptz,
    add column if not exists current_activity text default '',
    add column if not exists ban_reason text default '',
    add column if not exists avatar_path text default '';

-- SECURITY: Keep website profiles RLS policies (profiles_select_self, profiles_select_admin,
-- profiles_insert_self, profiles_update_self for mc_nickname) intact, and add a defense-in-depth
-- trigger blocking authenticated/anon from mutating privileged columns via direct PostgREST UPDATE.
alter table public.profiles enable row level security;

create or replace function public.profiles_protect_sensitive_columns()
returns trigger
language plpgsql
set search_path = public
as $$
declare
    v_old jsonb := to_jsonb(OLD);
    v_new jsonb := to_jsonb(NEW);
begin
    if current_user in ('anon', 'authenticated') then
        if (v_new->>'is_admin') is distinct from (v_old->>'is_admin')
           or (v_new->>'is_banned') is distinct from (v_old->>'is_banned')
           or (v_new->>'ban_reason') is distinct from (v_old->>'ban_reason')
           or (v_new->>'subscription_active') is distinct from (v_old->>'subscription_active')
           or (v_new->>'subscription_until') is distinct from (v_old->>'subscription_until')
           or (v_new->>'subscription_expires_at') is distinct from (v_old->>'subscription_expires_at')
           or (v_new->>'hwid') is distinct from (v_old->>'hwid')
           or (v_new->>'uid') is distinct from (v_old->>'uid')
           or (v_new->>'email') is distinct from (v_old->>'email') then
            raise exception 'FORBIDDEN_PROFILE_MUTATION';
        end if;
    end if;
    return NEW;
end;
$$;

drop trigger if exists trg_profiles_protect_sensitive_columns on public.profiles;
create trigger trg_profiles_protect_sensitive_columns
    before update on public.profiles
    for each row
    execute function public.profiles_protect_sensitive_columns();

create or replace function public.is_caller_banned()
returns boolean
language sql
security definer
stable
set search_path = public
as $$
    select coalesce((select p.is_banned from public.profiles p where p.id = auth.uid()), false);
$$;
grant execute on function public.is_caller_banned() to authenticated, service_role;

-- 2. Friendships table
create table if not exists public.friendships (
    id uuid primary key default gen_random_uuid(),
    requester_id uuid not null references auth.users(id) on delete cascade,
    addressee_id uuid not null references auth.users(id) on delete cascade,
    status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    constraint friendships_no_self check (requester_id <> addressee_id)
);

create unique index if not exists friendships_pair_unique_idx
    on public.friendships (least(requester_id, addressee_id), greatest(requester_id, addressee_id));

create index if not exists friendships_requester_idx on public.friendships (requester_id, status);
create index if not exists friendships_addressee_idx on public.friendships (addressee_id, status);

alter table public.friendships enable row level security;

drop policy if exists "friendships_select_own" on public.friendships;
create policy "friendships_select_own"
    on public.friendships for select
    to authenticated
    using (
        (auth.uid() = requester_id or auth.uid() = addressee_id)
        and not public.is_caller_banned()
    );

-- 3. Direct messages, media & shared modpack cards
create table if not exists public.friend_messages (
    id uuid primary key default gen_random_uuid(),
    sender_id uuid not null references auth.users(id) on delete cascade,
    receiver_id uuid not null references auth.users(id) on delete cascade,
    kind text not null default 'text' check (kind in ('text', 'modpack', 'media')),
    body text not null default '',
    payload jsonb not null default '{}'::jsonb,
    created_at timestamptz not null default now(),
    edited_at timestamptz,
    read_at timestamptz,
    constraint friend_messages_no_self check (sender_id <> receiver_id),
    constraint friend_messages_body_len check (char_length(body) <= 2000)
);

alter table public.friend_messages
    add column if not exists edited_at timestamptz;

-- Upgrade existing friend_messages kind check constraint to include 'media'
do $$
declare
    v_con text;
begin
    for v_con in
        select conname
        from pg_constraint
        where conrelid = 'public.friend_messages'::regclass
          and contype = 'c'
          and pg_get_constraintdef(oid) ilike '%kind%'
    loop
        execute format('alter table public.friend_messages drop constraint %I', v_con);
    end loop;
end;
$$;

alter table public.friend_messages
    add constraint friend_messages_kind_check check (kind in ('text', 'modpack', 'media', 'invite'));

create index if not exists friend_messages_convo_idx
    on public.friend_messages (least(sender_id, receiver_id), greatest(sender_id, receiver_id), created_at desc);

create index if not exists friend_messages_unread_idx
    on public.friend_messages (receiver_id, read_at)
    where read_at is null;

alter table public.friend_messages enable row level security;

drop policy if exists "friend_messages_select_own" on public.friend_messages;
create policy "friend_messages_select_own"
    on public.friend_messages for select
    to authenticated
    using (
        (auth.uid() = sender_id or auth.uid() = receiver_id)
        and not public.is_caller_banned()
    );

grant select on public.friendships to authenticated;
grant select on public.friend_messages to authenticated;
grant all on public.friendships to service_role;
grant all on public.friend_messages to service_role;

-- 3b. Official Shedness Bot announcements & targeted messages
create table if not exists public.bot_messages (
    id uuid primary key default gen_random_uuid(),
    target_user_id uuid references auth.users(id) on delete cascade,
    kind text not null default 'text' check (kind in ('text', 'modpack', 'media')),
    body text not null default '',
    payload jsonb not null default '{}'::jsonb,
    created_at timestamptz not null default now(),
    constraint bot_messages_body_len check (char_length(body) <= 2000)
);

create index if not exists bot_messages_target_created_idx
    on public.bot_messages (target_user_id, created_at desc);

alter table public.bot_messages enable row level security;

drop policy if exists "bot_messages_select_target" on public.bot_messages;
create policy "bot_messages_select_target"
    on public.bot_messages for select
    to authenticated
    using (target_user_id is null or target_user_id = auth.uid());

grant select on public.bot_messages to authenticated;
grant all on public.bot_messages to service_role;

create table if not exists public.bot_message_reads (
    user_id uuid primary key references auth.users(id) on delete cascade,
    last_read_at timestamptz not null default '1970-01-01T00:00:00Z'::timestamptz
);

alter table public.bot_message_reads enable row level security;

drop policy if exists "bot_message_reads_select_own" on public.bot_message_reads;
create policy "bot_message_reads_select_own"
    on public.bot_message_reads for select
    to authenticated
    using (auth.uid() = user_id);

grant select on public.bot_message_reads to authenticated;
grant all on public.bot_message_reads to service_role;

-- 4. Private Storage access helpers (shared-modpacks & shared-media)
create or replace function public.can_access_shared_modpack(p_object_name text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_owner_seg text := (storage.foldername(p_object_name))[1];
begin
    if v_uid is null or public.is_caller_banned() then
        return false;
    end if;
    return exists (
        select 1
        from public.friend_messages m
        where m.kind in ('modpack', 'invite')
          and coalesce(m.payload->>'storagePath', '') <> ''
          and m.payload->>'storagePath' = p_object_name
          and m.sender_id::text = v_owner_seg
          and (m.receiver_id = v_uid or m.sender_id = v_uid)
    )
    or (
        v_owner_seg = 'bot'
        and exists (
            select 1
            from public.bot_messages bm
            where bm.kind = 'modpack'
              and bm.payload->>'storagePath' = p_object_name
              and (bm.target_user_id is null or bm.target_user_id = v_uid)
        )
    );
end;
$$;
grant execute on function public.can_access_shared_modpack(text) to authenticated;

create or replace function public.can_access_shared_media(p_object_name text)
returns boolean
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_owner_seg text := (storage.foldername(p_object_name))[1];
begin
    if v_uid is null or public.is_caller_banned() then
        return false;
    end if;
    return exists (
        select 1
        from public.friend_messages m
        where m.kind = 'media'
          and m.payload->>'storagePath' = p_object_name
          and m.sender_id::text = v_owner_seg
          and (m.receiver_id = v_uid or m.sender_id = v_uid)
    )
    or (
        v_owner_seg = 'bot'
        and exists (
            select 1
            from public.bot_messages bm
            where bm.kind = 'media'
              and bm.payload->>'storagePath' = p_object_name
              and (bm.target_user_id is null or bm.target_user_id = v_uid)
        )
    );
end;
$$;
grant execute on function public.can_access_shared_media(text) to authenticated;

-- Per-user Storage quota helper (prevents disk exhaustion via direct Storage API uploads)
create or replace function public.check_storage_quota(p_bucket text, p_uid uuid)
returns boolean
language plpgsql
security definer
stable
set search_path = public
as $$
declare
    v_count int := 0;
    v_bytes bigint := 0;
begin
    if p_uid is null or public.is_caller_banned() then
        return false;
    end if;

    select
        count(*)::int,
        coalesce(sum(coalesce((so.metadata->>'size')::bigint, 0)), 0)::bigint
    into v_count, v_bytes
    from storage.objects so
    where so.bucket_id = p_bucket
      and (storage.foldername(so.name))[1] = p_uid::text;

    if p_bucket = 'avatars' then
        return v_count < 5 and v_bytes < 26214400; -- max 5 avatar files / 25 MB per user
    elsif p_bucket in ('shared-media', 'shared-modpacks') then
        return v_count < 25 and v_bytes < 262144000; -- max 25 active files / 250 MB per user per bucket
    end if;

    return false;
end;
$$;
grant execute on function public.check_storage_quota(text, uuid) to authenticated;

-- Private Storage bucket for shared .mrpack files (max 50 MB per pack)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
    'shared-modpacks',
    'shared-modpacks',
    false,
    52428800,
    array['application/zip', 'application/x-zip-compressed', 'application/octet-stream', 'application/x-modrinth-modpack+zip']
)
on conflict (id) do update
    set public = false,
        file_size_limit = 52428800,
        allowed_mime_types = array['application/zip', 'application/x-zip-compressed', 'application/octet-stream', 'application/x-modrinth-modpack+zip'];

drop policy if exists "shared_modpacks_upload_own" on storage.objects;
create policy "shared_modpacks_upload_own"
    on storage.objects for insert
    to authenticated
    with check (
        bucket_id = 'shared-modpacks'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
        and public.check_storage_quota('shared-modpacks', auth.uid())
    );

drop policy if exists "shared_modpacks_update_own" on storage.objects;
create policy "shared_modpacks_update_own"
    on storage.objects for update
    to authenticated
    using (
        bucket_id = 'shared-modpacks'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
    );

drop policy if exists "shared_modpacks_read_participants" on storage.objects;
create policy "shared_modpacks_read_participants"
    on storage.objects for select
    to authenticated
    using (
        bucket_id = 'shared-modpacks'
        and not public.is_caller_banned()
        and (
            (storage.foldername(name))[1] = auth.uid()::text
            or public.can_access_shared_modpack(name)
        )
    );

-- Private Storage bucket for chat photos, GIFs & videos (max 50 MB per file)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
    'shared-media',
    'shared-media',
    false,
    52428800,
    array['image/png', 'image/jpeg', 'image/webp', 'image/gif', 'video/mp4', 'video/webm', 'video/quicktime']
)
on conflict (id) do update
    set public = false,
        file_size_limit = 52428800,
        allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp', 'image/gif', 'video/mp4', 'video/webm', 'video/quicktime'];

drop policy if exists "shared_media_upload_own" on storage.objects;
create policy "shared_media_upload_own"
    on storage.objects for insert
    to authenticated
    with check (
        bucket_id = 'shared-media'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
        and public.check_storage_quota('shared-media', auth.uid())
    );

drop policy if exists "shared_media_update_own" on storage.objects;
create policy "shared_media_update_own"
    on storage.objects for update
    to authenticated
    using (
        bucket_id = 'shared-media'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
    );

drop policy if exists "shared_media_read_participants" on storage.objects;
create policy "shared_media_read_participants"
    on storage.objects for select
    to authenticated
    using (
        bucket_id = 'shared-media'
        and not public.is_caller_banned()
        and (
            (storage.foldername(name))[1] = auth.uid()::text
            or public.can_access_shared_media(name)
        )
    );

drop policy if exists "shared_buckets_delete_expired_participant" on storage.objects;
create policy "shared_buckets_delete_expired_participant"
    on storage.objects for delete
    to authenticated
    using (
        bucket_id in ('shared-media', 'shared-modpacks')
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
        and (
            created_at < now() - interval '48 hours'
            or not exists (
                select 1 from public.friend_messages m
                where m.payload->>'storagePath' = name
            )
        )
    );

-- Public Storage bucket for user profile avatars (max 5 MB, images only)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
    'avatars',
    'avatars',
    true,
    5242880,
    array['image/png', 'image/jpeg', 'image/webp', 'image/gif']
)
on conflict (id) do update
    set public = true,
        file_size_limit = 5242880,
        allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp', 'image/gif'];

drop policy if exists "avatars_public_read" on storage.objects;
create policy "avatars_public_read"
    on storage.objects for select
    to public
    using (bucket_id = 'avatars');

drop policy if exists "avatars_insert_own" on storage.objects;
create policy "avatars_insert_own"
    on storage.objects for insert
    to authenticated
    with check (
        bucket_id = 'avatars'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
        and public.check_storage_quota('avatars', auth.uid())
    );

drop policy if exists "avatars_update_own" on storage.objects;
create policy "avatars_update_own"
    on storage.objects for update
    to authenticated
    using (
        bucket_id = 'avatars'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
    );

drop policy if exists "avatars_delete_own" on storage.objects;
create policy "avatars_delete_own"
    on storage.objects for delete
    to authenticated
    using (
        bucket_id = 'avatars'
        and (storage.foldername(name))[1] = auth.uid()::text
        and not public.is_caller_banned()
    );

-- 5. Helper RPCs

create or replace function public.set_my_avatar(p_avatar_path text default '')
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_clean text := trim(coalesce(p_avatar_path, ''));
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;
    if v_clean <> '' then
        if v_clean !~ ('^' || v_uid::text || '/avatar_[0-9]+\.(png|jpg|jpeg|webp|gif)$') then
            return jsonb_build_object('ok', false, 'error', 'INVALID_AVATAR_PATH');
        end if;
    end if;

    update public.profiles
    set avatar_path = v_clean
    where id = v_uid;

    return jsonb_build_object('ok', true, 'avatarPath', v_clean);
end;
$$;

create or replace function public.heartbeat_presence(p_activity text default '')
returns void
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
begin
    if v_uid is null then
        return;
    end if;
    update public.profiles
    set last_seen_at = now(),
        current_activity = left(coalesce(p_activity, ''), 120)
    where id = v_uid
      and coalesce(is_banned, false) = false;
end;
$$;

create or replace function public.search_friend_candidates(p_query text)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_q text := trim(coalesce(p_query, ''));
    v_escaped text := '';
    v_num bigint := null;
    v_res jsonb;
begin
    if v_uid is null or public.is_caller_banned() then
        return '[]'::jsonb;
    end if;

    if v_q ~ '^#?[0-9]+$' then
        v_num := replace(v_q, '#', '')::bigint;
    elsif char_length(v_q) < 2 then
        return '[]'::jsonb;
    end if;

    v_escaped := replace(replace(replace(v_q, '\', '\\'), '%', '\%'), '_', '\_');

    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_res
    from (
        select
            p.id::text as id,
            coalesce(p.uid, 0) as uid,
            coalesce(nullif(trim(p.mc_nickname), ''), 'Player #' || coalesce(p.uid::text, '0')) as nickname,
            coalesce(p.avatar_path, '') as "avatarPath"
        from public.profiles p
        where p.id <> v_uid
          and p.id <> public.shedness_bot_id()
          and coalesce(p.is_banned, false) = false
          and (
              (v_num is not null and p.uid = v_num)
              or (v_num is null and p.mc_nickname ilike ('%' || v_escaped || '%') escape '\')
          )
        order by p.uid asc nulls last
        limit 12
    ) t;

    return v_res;
end;
$$;

create or replace function public.send_friend_request(p_target_uid bigint default 0, p_target_nick text default '')
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_target uuid;
    v_existing public.friendships%rowtype;
    v_q text := trim(coalesce(p_target_nick, ''));
    v_num bigint := case when coalesce(p_target_uid, 0) > 0 then p_target_uid else null end;
    v_recent_reqs int := 0;
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    -- Rate limit: max 10 outgoing requests per 60 seconds
    select count(*)::int into v_recent_reqs
    from public.friendships f
    where f.requester_id = v_uid
      and f.updated_at > now() - interval '60 seconds';
    if v_recent_reqs >= 10 then
        return jsonb_build_object('ok', false, 'error', 'RATE_LIMITED');
    end if;

    if v_num is null and v_q ~ '^#?[0-9]+$' then
        v_num := replace(v_q, '#', '')::bigint;
    end if;

    -- SECURITY: Match only by UID or mc_nickname (never enumerate email local-parts)
    select p.id into v_target
    from public.profiles p
    where p.id <> v_uid
      and p.id <> public.shedness_bot_id()
      and coalesce(p.is_banned, false) = false
      and (
          (v_num is not null and p.uid = v_num)
          or (v_q <> '' and lower(coalesce(p.mc_nickname, '')) = lower(v_q))
      )
    limit 1;

    if v_target is null then
        return jsonb_build_object('ok', false, 'error', 'USER_NOT_FOUND');
    end if;

    select * into v_existing
    from public.friendships f
    where least(f.requester_id, f.addressee_id) = least(v_uid, v_target)
      and greatest(f.requester_id, f.addressee_id) = greatest(v_uid, v_target)
    limit 1;

    if found then
        if v_existing.status = 'accepted' then
            return jsonb_build_object('ok', false, 'error', 'ALREADY_FRIENDS');
        end if;
        if v_existing.status = 'pending' then
            if v_existing.addressee_id = v_uid then
                update public.friendships
                set status = 'accepted', updated_at = now()
                where id = v_existing.id;
                return jsonb_build_object('ok', true, 'status', 'accepted');
            end if;
            return jsonb_build_object('ok', false, 'error', 'REQUEST_ALREADY_SENT');
        end if;
        -- Re-open previously declined request
        update public.friendships
        set requester_id = v_uid,
            addressee_id = v_target,
            status = 'pending',
            updated_at = now()
        where id = v_existing.id;
        return jsonb_build_object('ok', true, 'status', 'pending');
    end if;

    insert into public.friendships (requester_id, addressee_id, status)
    values (v_uid, v_target, 'pending');

    return jsonb_build_object('ok', true, 'status', 'pending');
end;
$$;

create or replace function public.respond_friend_request(p_friendship_id uuid, p_accept boolean)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_row public.friendships%rowtype;
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    select * into v_row
    from public.friendships f
    where f.id = p_friendship_id
      and (f.addressee_id = v_uid or (not p_accept and f.requester_id = v_uid))
      and f.status = 'pending'
    limit 1;

    if not found then
        return jsonb_build_object('ok', false, 'error', 'REQUEST_NOT_FOUND');
    end if;

    if p_accept then
        update public.friendships set status = 'accepted', updated_at = now() where id = v_row.id;
        return jsonb_build_object('ok', true, 'status', 'accepted');
    else
        delete from public.friendships where id = v_row.id;
        return jsonb_build_object('ok', true, 'status', 'declined');
    end if;
end;
$$;

create or replace function public.remove_friend(p_friend_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    if p_friend_id = public.shedness_bot_id() then
        return jsonb_build_object('ok', false, 'error', 'CANNOT_REMOVE_SYSTEM_BOT');
    end if;

    delete from public.friendships f
    where least(f.requester_id, f.addressee_id) = least(v_uid, p_friend_id)
      and greatest(f.requester_id, f.addressee_id) = greatest(v_uid, p_friend_id);

    return jsonb_build_object('ok', true);
end;
$$;

create or replace function public.get_friends_overview()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_bot_id uuid := public.shedness_bot_id();
    v_banned boolean := public.is_caller_banned();
    v_ban_reason text := '';
    v_my_avatar_path text := '';
    v_bot_read_at timestamptz := '1970-01-01T00:00:00Z'::timestamptz;
    v_bot_unread int := 0;
    v_bot_last jsonb := null;
    v_bot_entry jsonb;
    v_user_friends jsonb;
    v_friends jsonb;
    v_incoming jsonb;
    v_outgoing jsonb;
    v_friend_unread int := 0;
begin
    if v_uid is null then
        return jsonb_build_object('friends', '[]'::jsonb, 'incoming', '[]'::jsonb, 'outgoing', '[]'::jsonb, 'totalUnread', 0, 'viewerBanned', false, 'banReason', '', 'myAvatarPath', '');
    end if;

    select coalesce(p.ban_reason, ''), coalesce(p.avatar_path, '')
    into v_ban_reason, v_my_avatar_path
    from public.profiles p
    where p.id = v_uid;
    if not v_banned then
        v_ban_reason := '';
    end if;

    select coalesce(r.last_read_at, '1970-01-01T00:00:00Z'::timestamptz)
    into v_bot_read_at
    from public.bot_message_reads r
    where r.user_id = v_uid;

    select count(*)::int
    into v_bot_unread
    from public.bot_messages bm
    where (bm.target_user_id is null or bm.target_user_id = v_uid)
      and bm.created_at > coalesce(v_bot_read_at, '1970-01-01T00:00:00Z'::timestamptz);

    select jsonb_build_object(
        'kind', bm.kind,
        'body', bm.body,
        'packName', coalesce(bm.payload->>'packName', ''),
        'mediaType', coalesce(bm.payload->>'mediaType', ''),
        'createdAt', extract(epoch from bm.created_at)::bigint
    )
    into v_bot_last
    from public.bot_messages bm
    where bm.target_user_id is null or bm.target_user_id = v_uid
    order by bm.created_at desc
    limit 1;

    v_bot_entry := jsonb_build_object(
        'friendshipId', v_bot_id::text,
        'userId', v_bot_id::text,
        'uid', 0,
        'nickname', 'Shedness',
        'online', true,
        'isSystem', true,
        'isBanned', false,
        'canRemove', false,
        'readOnly', true,
        'activity', '',
        'unreadCount', coalesce(v_bot_unread, 0),
        'lastMessage', v_bot_last
    );

    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_user_friends
    from (
        select
            f.id::text as "friendshipId",
            p.id::text as "userId",
            coalesce(p.uid, 0) as uid,
            coalesce(nullif(p.mc_nickname, ''), split_part(coalesce(p.email, 'Player'), '@', 1)) as nickname,
            coalesce(p.avatar_path, '') as "avatarPath",
            (not coalesce(p.is_banned, false) and p.last_seen_at is not null and p.last_seen_at > now() - interval '90 seconds') as online,
            false as "isSystem",
            coalesce(p.is_banned, false) as "isBanned",
            (not v_banned) as "canRemove",
            false as "readOnly",
            v_banned as locked,
            case when coalesce(p.is_banned, false) then '' else coalesce(p.current_activity, '') end as activity,
            (
                select count(*)::int
                from public.friend_messages m
                where m.sender_id = p.id
                  and m.receiver_id = v_uid
                  and m.read_at is null
            ) as "unreadCount",
            (
                select jsonb_build_object(
                    'kind', lm.kind,
                    'body', lm.body,
                    'packName', coalesce(lm.payload->>'packName', ''),
                    'mediaType', coalesce(lm.payload->>'mediaType', ''),
                    'createdAt', extract(epoch from lm.created_at)::bigint
                )
                from public.friend_messages lm
                where least(lm.sender_id, lm.receiver_id) = least(v_uid, p.id)
                  and greatest(lm.sender_id, lm.receiver_id) = greatest(v_uid, p.id)
                order by lm.created_at desc
                limit 1
            ) as "lastMessage"
        from public.friendships f
        join public.profiles p
          on p.id = case when f.requester_id = v_uid then f.addressee_id else f.requester_id end
        where f.status = 'accepted'
          and (f.requester_id = v_uid or f.addressee_id = v_uid)
        order by online desc, "unreadCount" desc, nickname asc
    ) t;

    v_friends := jsonb_build_array(v_bot_entry) || coalesce(v_user_friends, '[]'::jsonb);

    if v_banned then
        v_incoming := '[]'::jsonb;
        v_outgoing := '[]'::jsonb;
        v_friend_unread := 0;
    else
        select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
        into v_incoming
        from (
            select
                f.id::text as "friendshipId",
                p.id::text as "userId",
                coalesce(p.uid, 0) as uid,
                coalesce(nullif(p.mc_nickname, ''), split_part(coalesce(p.email, 'Player'), '@', 1)) as nickname,
                coalesce(p.avatar_path, '') as "avatarPath",
                extract(epoch from f.created_at)::bigint as "createdAt"
            from public.friendships f
            join public.profiles p on p.id = f.requester_id
            where f.addressee_id = v_uid and f.status = 'pending'
            order by f.created_at desc
        ) t;

        select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
        into v_outgoing
        from (
            select
                f.id::text as "friendshipId",
                p.id::text as "userId",
                coalesce(p.uid, 0) as uid,
                coalesce(nullif(p.mc_nickname, ''), split_part(coalesce(p.email, 'Player'), '@', 1)) as nickname,
                coalesce(p.avatar_path, '') as "avatarPath",
                extract(epoch from f.created_at)::bigint as "createdAt"
            from public.friendships f
            join public.profiles p on p.id = f.addressee_id
            where f.requester_id = v_uid and f.status = 'pending'
            order by f.created_at desc
        ) t;

        select count(*)::int into v_friend_unread
        from public.friend_messages m
        where m.receiver_id = v_uid and m.read_at is null;
    end if;

    return jsonb_build_object(
        'friends', v_friends,
        'incoming', v_incoming,
        'outgoing', v_outgoing,
        'totalUnread', coalesce(v_friend_unread, 0) + coalesce(v_bot_unread, 0),
        'viewerBanned', v_banned,
        'banReason', coalesce(v_ban_reason, ''),
        'myAvatarPath', coalesce(v_my_avatar_path, '')
    );
end;
$$;

create or replace function public.get_friend_messages(p_friend_id uuid, p_limit int default 80)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_bot_id uuid := public.shedness_bot_id();
    v_res jsonb;
begin
    if v_uid is null then
        return '[]'::jsonb;
    end if;

    if p_friend_id = v_bot_id then
        insert into public.bot_message_reads (user_id, last_read_at)
        values (v_uid, now())
        on conflict (user_id) do update
            set last_read_at = now();

        select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
        into v_res
        from (
            select
                m.id::text as id,
                v_bot_id::text as "senderId",
                v_uid::text as "receiverId",
                false as "isMine",
                m.kind,
                m.body,
                m.payload,
                case
                    when m.kind = 'media' and coalesce(m.payload->>'localAsset', '') <> '' then true
                    when m.kind = 'media' then exists (
                        select 1 from storage.objects so
                        where so.bucket_id = 'shared-media'
                          and so.name = m.payload->>'storagePath'
                    )
                    when m.kind = 'modpack' then exists (
                        select 1 from storage.objects so
                        where so.bucket_id = 'shared-modpacks'
                          and so.name = m.payload->>'storagePath'
                    )
                    else true
                end as "cloudAvailable",
                extract(epoch from m.created_at)::bigint as "createdAt"
            from (
                select *
                from public.bot_messages bm
                where bm.target_user_id is null or bm.target_user_id = v_uid
                order by bm.created_at desc
                limit greatest(1, least(coalesce(p_limit, 80), 200))
            ) m
            order by m.created_at asc
        ) t;

        return v_res;
    end if;

    if public.is_caller_banned() then
        return '[]'::jsonb;
    end if;

    update public.friend_messages
    set read_at = now()
    where sender_id = p_friend_id
      and receiver_id = v_uid
      and read_at is null;

    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_res
    from (
        select
            m.id::text as id,
            m.sender_id::text as "senderId",
            m.receiver_id::text as "receiverId",
            (m.sender_id = v_uid) as "isMine",
            m.kind,
            m.body,
            m.payload,
            case
                when m.kind = 'media' then exists (
                    select 1 from storage.objects so
                    where so.bucket_id = 'shared-media'
                      and so.name = m.payload->>'storagePath'
                )
                when m.kind = 'modpack' then exists (
                    select 1 from storage.objects so
                    where so.bucket_id = 'shared-modpacks'
                      and so.name = m.payload->>'storagePath'
                )
                when m.kind = 'invite' and coalesce(m.payload->>'storagePath', '') <> '' then exists (
                    select 1 from storage.objects so
                    where so.bucket_id = 'shared-modpacks'
                      and so.name = m.payload->>'storagePath'
                )
                else true
            end as "cloudAvailable",
            extract(epoch from m.created_at)::bigint as "createdAt",
            case when m.edited_at is not null then extract(epoch from m.edited_at)::bigint else null end as "editedAt"
        from (
            select *
            from public.friend_messages fm
            where least(fm.sender_id, fm.receiver_id) = least(v_uid, p_friend_id)
              and greatest(fm.sender_id, fm.receiver_id) = greatest(v_uid, p_friend_id)
            order by fm.created_at desc
            limit greatest(1, least(coalesce(p_limit, 80), 200))
        ) m
        order by m.created_at asc
    ) t;

    return v_res;
end;
$$;

create or replace function public.send_friend_message(
    p_friend_id uuid,
    p_kind text default 'text',
    p_body text default '',
    p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_is_friend boolean := false;
    v_target_banned boolean := false;
    v_clean_body text := trim(coalesce(p_body, ''));
    v_clean_payload jsonb := '{}'::jsonb;
    v_sp text := '';
    v_bucket text := '';
    v_owns_object boolean := false;
    v_actual_size bigint := 0;
    v_recent_msgs int := 0;
    v_media_type text := 'image';
    v_mime_type text := 'image/png';
    v_mods_count int := 0;
    v_server_port int := 25565;
    v_msg public.friend_messages%rowtype;
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    -- Rate limit: max 15 messages per 10 seconds per sender
    select count(*)::int into v_recent_msgs
    from public.friend_messages fm
    where fm.sender_id = v_uid
      and fm.created_at > now() - interval '10 seconds';
    if v_recent_msgs >= 15 then
        return jsonb_build_object('ok', false, 'error', 'RATE_LIMITED');
    end if;

    if p_friend_id = public.shedness_bot_id() then
        return jsonb_build_object('ok', false, 'error', 'BOT_READ_ONLY');
    end if;

    select coalesce(p.is_banned, false)
    into v_target_banned
    from public.profiles p
    where p.id = p_friend_id;

    if coalesce(v_target_banned, false) then
        return jsonb_build_object('ok', false, 'error', 'TARGET_USER_BANNED');
    end if;

    if p_kind not in ('text', 'modpack', 'media', 'invite') then
        return jsonb_build_object('ok', false, 'error', 'INVALID_MESSAGE_KIND');
    end if;

    if p_kind = 'text' and v_clean_body = '' then
        return jsonb_build_object('ok', false, 'error', 'EMPTY_MESSAGE');
    end if;

    select exists (
        select 1 from public.friendships f
        where f.status = 'accepted'
          and least(f.requester_id, f.addressee_id) = least(v_uid, p_friend_id)
          and greatest(f.requester_id, f.addressee_id) = greatest(v_uid, p_friend_id)
    ) into v_is_friend;

    if not v_is_friend then
        return jsonb_build_object('ok', false, 'error', 'NOT_FRIENDS');
    end if;

    if p_kind in ('media', 'modpack') then
        if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
            return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
        end if;
        v_sp := trim(coalesce(p_payload->>'storagePath', ''));
        if v_sp = '' or v_sp !~ ('^' || v_uid::text || '/[A-Za-z0-9._-]+$') then
            return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
        end if;
        v_bucket := case when p_kind = 'media' then 'shared-media' else 'shared-modpacks' end;
        select
            true,
            coalesce((so.metadata->>'size')::bigint, 0)
        into v_owns_object, v_actual_size
        from storage.objects so
        where so.bucket_id = v_bucket
          and so.name = v_sp
          and (so.owner = v_uid or (storage.foldername(so.name))[1] = v_uid::text)
        limit 1;
        if not coalesce(v_owns_object, false) then
            return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
        end if;

        if p_kind = 'media' then
            v_media_type := lower(trim(coalesce(p_payload->>'mediaType', 'image')));
            if v_media_type not in ('image', 'video', 'gif') then
                v_media_type := 'image';
            end if;
            v_mime_type := lower(trim(coalesce(p_payload->>'mimeType', 'image/png')));
            if v_mime_type !~ '^(image|video)/[a-z0-9.+-]+$' then
                v_mime_type := 'image/png';
            end if;
            v_clean_payload := jsonb_build_object(
                'mediaType', v_media_type,
                'mimeType', left(v_mime_type, 64),
                'fileName', left(coalesce(p_payload->>'fileName', 'media'), 180),
                'fileSize', v_actual_size,
                'sha256', left(coalesce(p_payload->>'sha256', ''), 64),
                'storagePath', v_sp
            );
        else
            if coalesce(p_payload->>'modsCount', '') ~ '^[0-9]{1,5}$' then
                v_mods_count := (p_payload->>'modsCount')::int;
            end if;
            v_clean_payload := jsonb_build_object(
                'packName', left(coalesce(p_payload->>'packName', 'Modpack'), 120),
                'mcVersion', left(coalesce(p_payload->>'mcVersion', ''), 48),
                'loader', left(coalesce(p_payload->>'loader', 'vanilla'), 32),
                'loaderVersion', left(coalesce(p_payload->>'loaderVersion', ''), 64),
                'modsCount', v_mods_count,
                'fileSize', v_actual_size,
                'sha256', left(coalesce(p_payload->>'sha256', ''), 64),
                'storagePath', v_sp
            );
        end if;
    elsif p_kind = 'invite' then
        if p_payload is null or jsonb_typeof(p_payload) <> 'object' then
            return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
        end if;
        if trim(coalesce(p_payload->>'serverHost', '')) !~ '^[A-Za-z0-9.\-:\[\]]{1,128}$' then
            return jsonb_build_object('ok', false, 'error', 'INVALID_SERVER_ADDRESS');
        end if;
        v_sp := trim(coalesce(p_payload->>'storagePath', ''));
        if v_sp <> '' then
            if v_sp !~ ('^' || v_uid::text || '/[A-Za-z0-9._-]+$') then
                return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
            end if;
            select
                true,
                coalesce((so.metadata->>'size')::bigint, 0)
            into v_owns_object, v_actual_size
            from storage.objects so
            where so.bucket_id = 'shared-modpacks'
              and so.name = v_sp
              and (so.owner = v_uid or (storage.foldername(so.name))[1] = v_uid::text)
            limit 1;
            if not coalesce(v_owns_object, false) then
                return jsonb_build_object('ok', false, 'error', 'INVALID_ATTACHMENT');
            end if;
        end if;
        if coalesce(p_payload->>'serverPort', '') ~ '^[0-9]{1,5}$' then
            v_server_port := greatest(1, least((p_payload->>'serverPort')::int, 65535));
        end if;
        if coalesce(p_payload->>'modsCount', '') ~ '^[0-9]{1,5}$' then
            v_mods_count := (p_payload->>'modsCount')::int;
        end if;
        v_clean_payload := jsonb_build_object(
            'inviteVersion', 1,
            'serverHost', trim(coalesce(p_payload->>'serverHost', '')),
            'serverPort', v_server_port,
            'serverName', left(coalesce(p_payload->>'serverName', ''), 80),
            'packName', left(coalesce(p_payload->>'packName', 'Modpack'), 120),
            'profileId', left(coalesce(p_payload->>'profileId', ''), 64),
            'mcVersion', left(coalesce(p_payload->>'mcVersion', ''), 48),
            'loader', left(coalesce(p_payload->>'loader', 'vanilla'), 32),
            'loaderVersion', left(coalesce(p_payload->>'loaderVersion', ''), 64),
            'modsCount', v_mods_count,
            'fileSize', v_actual_size,
            'sha256', left(coalesce(p_payload->>'sha256', ''), 64),
            'storagePath', v_sp
        );
    end if;

    insert into public.friend_messages (sender_id, receiver_id, kind, body, payload)
    values (
        v_uid,
        p_friend_id,
        p_kind,
        left(v_clean_body, 2000),
        v_clean_payload
    )
    returning * into v_msg;

    return jsonb_build_object(
        'ok', true,
        'message', jsonb_build_object(
            'id', v_msg.id::text,
            'senderId', v_msg.sender_id::text,
            'receiverId', v_msg.receiver_id::text,
            'isMine', true,
            'kind', v_msg.kind,
            'body', v_msg.body,
            'payload', v_msg.payload,
            'createdAt', extract(epoch from v_msg.created_at)::bigint,
            'editedAt', null
        )
    );
end;
$$;

create or replace function public.edit_friend_message(
    p_message_id uuid,
    p_body text
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_clean_body text := trim(coalesce(p_body, ''));
    v_existing public.friend_messages%rowtype;
    v_updated public.friend_messages%rowtype;
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    select * into v_existing
    from public.friend_messages
    where id = p_message_id;

    if not found then
        return jsonb_build_object('ok', false, 'error', 'MESSAGE_NOT_FOUND');
    end if;
    if v_existing.sender_id <> v_uid then
        return jsonb_build_object('ok', false, 'error', 'FORBIDDEN');
    end if;
    if v_existing.kind not in ('text', 'media') then
        return jsonb_build_object('ok', false, 'error', 'CANNOT_EDIT_KIND');
    end if;
    if v_existing.kind = 'text' and v_clean_body = '' then
        return jsonb_build_object('ok', false, 'error', 'EMPTY_MESSAGE');
    end if;

    update public.friend_messages
    set body = left(v_clean_body, 2000),
        edited_at = now()
    where id = p_message_id
      and sender_id = v_uid
    returning * into v_updated;

    return jsonb_build_object(
        'ok', true,
        'message', jsonb_build_object(
            'id', v_updated.id::text,
            'senderId', v_updated.sender_id::text,
            'receiverId', v_updated.receiver_id::text,
            'isMine', true,
            'kind', v_updated.kind,
            'body', v_updated.body,
            'payload', v_updated.payload,
            'createdAt', extract(epoch from v_updated.created_at)::bigint,
            'editedAt', extract(epoch from v_updated.edited_at)::bigint
        )
    );
end;
$$;

create or replace function public.delete_friend_message(p_message_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_existing public.friend_messages%rowtype;
begin
    if v_uid is null then
        return jsonb_build_object('ok', false, 'error', 'UNAUTHORIZED');
    end if;
    if public.is_caller_banned() then
        return jsonb_build_object('ok', false, 'error', 'ACCOUNT_BANNED');
    end if;

    select * into v_existing
    from public.friend_messages
    where id = p_message_id;

    if not found then
        return jsonb_build_object('ok', false, 'error', 'MESSAGE_NOT_FOUND');
    end if;
    if v_existing.sender_id <> v_uid then
        return jsonb_build_object('ok', false, 'error', 'FORBIDDEN');
    end if;

    delete from public.friend_messages
    where id = p_message_id
      and sender_id = v_uid;

    return jsonb_build_object(
        'ok', true,
        'id', v_existing.id::text,
        'kind', v_existing.kind,
        'storagePath', coalesce(v_existing.payload->>'storagePath', '')
    );
end;
$$;

-- 6. Admin-only Bot RPCs (service_role ONLY — NEVER executable by players)
drop function if exists public.bot_send_message(text, text, jsonb, bigint, text);
create or replace function public.bot_send_message(
    p_kind text default 'text',
    p_body text default '',
    p_payload jsonb default '{}'::jsonb,
    p_target_uid bigint default 0,
    p_target_nick text default '',
    p_target_user_id uuid default null
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_target uuid := p_target_user_id;
    v_q text := trim(coalesce(p_target_nick, ''));
    v_num bigint := case when coalesce(p_target_uid, 0) > 0 then p_target_uid else null end;
    v_clean_body text := trim(coalesce(p_body, ''));
    v_row public.bot_messages%rowtype;
begin
    if p_kind not in ('text', 'modpack', 'media') then
        return jsonb_build_object('ok', false, 'error', 'INVALID_MESSAGE_KIND');
    end if;

    if p_kind = 'text' and v_clean_body = '' then
        return jsonb_build_object('ok', false, 'error', 'EMPTY_MESSAGE');
    end if;

    if v_target is null then
        if v_num is null and v_q ~ '^#?[0-9]+$' then
            v_num := replace(v_q, '#', '')::bigint;
        end if;

        if v_num is not null or v_q <> '' then
            select p.id into v_target
            from public.profiles p
            where (v_num is not null and p.uid = v_num)
               or (v_q <> '' and (lower(coalesce(p.mc_nickname, '')) = lower(v_q)
                   or lower(split_part(coalesce(p.email, ''), '@', 1)) = lower(v_q)))
            limit 1;

            if v_target is null then
                return jsonb_build_object('ok', false, 'error', 'USER_NOT_FOUND');
            end if;
        end if;
    end if;

    insert into public.bot_messages (target_user_id, kind, body, payload)
    values (v_target, p_kind, left(v_clean_body, 2000), coalesce(p_payload, '{}'::jsonb))
    returning * into v_row;

    return jsonb_build_object(
        'ok', true,
        'id', v_row.id::text,
        'broadcast', (v_row.target_user_id is null),
        'targetUserId', coalesce(v_row.target_user_id::text, ''),
        'createdAt', extract(epoch from v_row.created_at)::bigint
    );
end;
$$;

create or replace function public.bot_list_messages(p_limit int default 20)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_res jsonb;
begin
    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_res
    from (
        select
            bm.id::text as id,
            bm.kind,
            bm.body,
            bm.payload,
            (bm.target_user_id is null) as broadcast,
            coalesce(p.uid, 0) as "targetUid",
            coalesce(nullif(p.mc_nickname, ''), split_part(coalesce(p.email, ''), '@', 1)) as "targetNick",
            extract(epoch from bm.created_at)::bigint as "createdAt"
        from public.bot_messages bm
        left join public.profiles p on p.id = bm.target_user_id
        order by bm.created_at desc
        limit greatest(1, least(coalesce(p_limit, 20), 100))
    ) t;

    return v_res;
end;
$$;

create or replace function public.list_my_expired_storage_objects(
    p_max_age_hours int default 48,
    p_limit int default 20
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_uid uuid := auth.uid();
    v_hours int := greatest(48, coalesce(p_max_age_hours, 48));
    v_res jsonb;
begin
    if v_uid is null or public.is_caller_banned() then
        return '[]'::jsonb;
    end if;

    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_res
    from (
        select
            so.bucket_id as "bucketId",
            so.name
        from storage.objects so
        where so.created_at < now() - make_interval(hours => v_hours)
          and so.bucket_id in ('shared-media', 'shared-modpacks')
          and (storage.foldername(so.name))[1] = v_uid::text
        order by so.created_at asc
        limit greatest(1, least(coalesce(p_limit, 20), 50))
    ) t;

    return v_res;
end;
$$;

create or replace function public.bot_get_storage_overview(
    p_max_age_hours int default 48,
    p_limit int default 200
)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_hours int := greatest(0, coalesce(p_max_age_hours, 48));
    v_media_bytes bigint := 0;
    v_media_count int := 0;
    v_pack_bytes bigint := 0;
    v_pack_count int := 0;
    v_expired jsonb;
begin
    select
        count(*)::int,
        coalesce(sum(coalesce((so.metadata->>'size')::bigint, 0)), 0)::bigint
    into v_media_count, v_media_bytes
    from storage.objects so
    where so.bucket_id = 'shared-media';

    select
        count(*)::int,
        coalesce(sum(coalesce((so.metadata->>'size')::bigint, 0)), 0)::bigint
    into v_pack_count, v_pack_bytes
    from storage.objects so
    where so.bucket_id = 'shared-modpacks';

    select coalesce(jsonb_agg(row_to_json(t)), '[]'::jsonb)
    into v_expired
    from (
        select
            so.bucket_id as "bucketId",
            so.name,
            coalesce((so.metadata->>'size')::bigint, 0)::bigint as "sizeBytes",
            extract(epoch from so.created_at)::bigint as "createdAt"
        from storage.objects so
        where so.bucket_id in ('shared-media', 'shared-modpacks')
          and so.created_at < now() - make_interval(hours => v_hours)
        order by so.created_at asc
        limit greatest(1, least(coalesce(p_limit, 200), 500))
    ) t;

    return jsonb_build_object(
        'mediaCount', v_media_count,
        'mediaBytes', v_media_bytes,
        'modpackCount', v_pack_count,
        'modpackBytes', v_pack_bytes,
        'totalBytes', v_media_bytes + v_pack_bytes,
        'expiredObjects', v_expired
    );
end;
$$;

create or replace function public.bot_delete_message(p_message_id uuid)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
    v_row public.bot_messages%rowtype;
begin
    delete from public.bot_messages where id = p_message_id returning * into v_row;
    if not found then
        return jsonb_build_object('ok', false);
    end if;
    return jsonb_build_object(
        'ok', true,
        'kind', v_row.kind,
        'storagePath', coalesce(v_row.payload->>'storagePath', '')
    );
end;
$$;

grant execute on function public.shedness_bot_id() to authenticated, service_role;
grant execute on function public.set_my_avatar(text) to authenticated;
grant execute on function public.heartbeat_presence(text) to authenticated;
grant execute on function public.search_friend_candidates(text) to authenticated;
grant execute on function public.send_friend_request(bigint, text) to authenticated;
grant execute on function public.respond_friend_request(uuid, boolean) to authenticated;
grant execute on function public.remove_friend(uuid) to authenticated;
grant execute on function public.get_friends_overview() to authenticated;
grant execute on function public.get_friend_messages(uuid, int) to authenticated;
grant execute on function public.send_friend_message(uuid, text, text, jsonb) to authenticated;
grant execute on function public.edit_friend_message(uuid, text) to authenticated;
grant execute on function public.delete_friend_message(uuid) to authenticated;
grant execute on function public.list_my_expired_storage_objects(int, int) to authenticated;

revoke all on function public.bot_send_message(text, text, jsonb, bigint, text, uuid) from public, anon, authenticated;
grant execute on function public.bot_send_message(text, text, jsonb, bigint, text, uuid) to service_role;
revoke all on function public.bot_list_messages(int) from public, anon, authenticated;
grant execute on function public.bot_list_messages(int) to service_role;
revoke all on function public.bot_get_storage_overview(int, int) from public, anon, authenticated;
grant execute on function public.bot_get_storage_overview(int, int) to service_role;
revoke all on function public.bot_delete_message(uuid) from public, anon, authenticated;
grant execute on function public.bot_delete_message(uuid) to service_role;
