create extension if not exists pgcrypto;
create table if not exists public.profiles(telegram_id text primary key,username text,first_name text not null default 'Player',last_name text,photo_url text,gcoin_balance bigint not null default 0 check(gcoin_balance>=0),created_at timestamptz not null default now(),last_seen_at timestamptz not null default now());
create table if not exists public.coin_ledger(id uuid primary key default gen_random_uuid(),telegram_id text not null references public.profiles(telegram_id) on delete cascade,amount bigint not null check(amount<>0),entry_type text not null check(entry_type in('game_reward','task_reward','referral_reward','admin_adjustment','game_stake','refund')),description text not null default '',idempotency_key text unique,created_at timestamptz not null default now());
create table if not exists public.referrals(id uuid primary key default gen_random_uuid(),referrer_telegram_id text not null references public.profiles(telegram_id) on delete cascade,referred_telegram_id text not null unique references public.profiles(telegram_id) on delete cascade,status text not null default 'pending' check(status in('pending','qualified','rejected')),created_at timestamptz not null default now(),qualified_at timestamptz);
create table if not exists public.game_sessions(id uuid primary key default gen_random_uuid(),telegram_id text not null references public.profiles(telegram_id) on delete cascade,game_code text not null,score integer not null default 0 check(score>=0),reward bigint not null default 0 check(reward>=0),status text not null default 'completed' check(status in('pending','completed','rejected')),created_at timestamptz not null default now());
create table if not exists public.tasks(id uuid primary key default gen_random_uuid(),code text not null unique,title text not null,description text not null default '',reward bigint not null default 0 check(reward>=0),is_active boolean not null default true,created_at timestamptz not null default now());
create table if not exists public.task_claims(id uuid primary key default gen_random_uuid(),task_id uuid not null references public.tasks(id) on delete cascade,telegram_id text not null references public.profiles(telegram_id) on delete cascade,status text not null default 'claimed' check(status in('claimed','approved','rejected')),created_at timestamptz not null default now(),unique(task_id,telegram_id));
create index if not exists ledger_user_date on public.coin_ledger(telegram_id,created_at desc);
create index if not exists referrals_referrer on public.referrals(referrer_telegram_id,status);
create index if not exists sessions_user_date on public.game_sessions(telegram_id,created_at desc);
alter table public.profiles enable row level security;alter table public.coin_ledger enable row level security;alter table public.referrals enable row level security;alter table public.game_sessions enable row level security;alter table public.tasks enable row level security;alter table public.task_claims enable row level security;
insert into public.tasks(code,title,description,reward) values('welcome','Welcome to NatThar','Complete your first secure Telegram sign-in.',10),('invite_friend','Invite a friend','Invite a friend who joins and qualifies.',25) on conflict(code) do nothing;
create or replace function public.apply_gcoin(p_telegram_id text,p_amount bigint,p_entry_type text,p_description text,p_idempotency_key text) returns bigint language plpgsql security definer set search_path=public as $$
declare b bigint;
begin
 if p_amount=0 then raise exception 'zero amount';end if;
 if p_entry_type not in('game_reward','task_reward','referral_reward','admin_adjustment','game_stake','refund') then raise exception 'invalid entry type';end if;
 if p_idempotency_key is not null and exists(select 1 from coin_ledger where idempotency_key=p_idempotency_key) then select gcoin_balance into b from profiles where telegram_id=p_telegram_id;return b;end if;
 update profiles set gcoin_balance=gcoin_balance+p_amount where telegram_id=p_telegram_id and gcoin_balance+p_amount>=0 returning gcoin_balance into b;
 if b is null then raise exception 'profile missing or insufficient balance';end if;
 insert into coin_ledger(telegram_id,amount,entry_type,description,idempotency_key) values(p_telegram_id,p_amount,p_entry_type,coalesce(p_description,''),p_idempotency_key);return b;
end;$$;
revoke all on function public.apply_gcoin(text,bigint,text,text,text) from public,anon,authenticated;
grant execute on function public.apply_gcoin(text,bigint,text,text,text) to service_role;

-- Claiming a task and crediting its reward happen in one transaction.
create or replace function public.claim_task(p_telegram_id text,p_code text) returns bigint
language plpgsql security definer set search_path=public as $$
declare t tasks%rowtype; new_balance bigint;
begin
 select * into t from tasks where code=p_code and is_active=true;
 if not found then raise exception 'task not found'; end if;
 insert into task_claims(task_id,telegram_id,status) values(t.id,p_telegram_id,'approved')
 on conflict(task_id,telegram_id) do nothing;
 if not found then raise exception 'already claimed'; end if;
 new_balance := public.apply_gcoin(p_telegram_id,t.reward,'task_reward','Task reward: '||t.title,'task:'||t.id::text||':'||p_telegram_id);
 return new_balance;
end; $$;
revoke all on function public.claim_task(text,text) from public,anon,authenticated;
grant execute on function public.claim_task(text,text) to service_role;
