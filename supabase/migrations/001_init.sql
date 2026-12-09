-- NatThar initial schema. Run in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  telegram_id text primary key,
  username text,
  first_name text not null default 'Player',
  last_name text,
  photo_url text,
  gcoin_balance bigint not null default 0 check (gcoin_balance >= 0),
  created_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);

create table if not exists public.coin_ledger (
  id uuid primary key default gen_random_uuid(),
  telegram_id text not null references public.profiles(telegram_id) on delete cascade,
  amount bigint not null check (amount <> 0),
  entry_type text not null check (entry_type in ('game_reward','task_reward','referral_reward','admin_adjustment','game_stake','refund')),
  description text not null default '',
  idempotency_key text unique,
  created_at timestamptz not null default now()
);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_telegram_id text not null references public.profiles(telegram_id) on delete cascade,
  referred_telegram_id text not null unique references public.profiles(telegram_id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','qualified','rejected')),
  created_at timestamptz not null default now(),
  qualified_at timestamptz
);

create table if not exists public.game_sessions (
  id uuid primary key default gen_random_uuid(),
  telegram_id text not null references public.profiles(telegram_id) on delete cascade,
  game_code text not null,
  score integer not null default 0 check (score >= 0),
  reward bigint not null default 0 check (reward >= 0),
  status text not null default 'completed' check (status in ('pending','completed','rejected')),
  created_at timestamptz not null default now()
);

create table if not exists public.tasks (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  title text not null,
  description text not null default '',
  reward bigint not null default 0 check (reward >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.task_claims (
  id uuid primary key default gen_random_uuid(),
  task_id uuid not null references public.tasks(id) on delete cascade,
  telegram_id text not null references public.profiles(telegram_id) on delete cascade,
  status text not null default 'claimed' check (status in ('claimed','approved','rejected')),
  created_at timestamptz not null default now(),
  unique(task_id, telegram_id)
);

create index if not exists coin_ledger_user_created_idx on public.coin_ledger(telegram_id, created_at desc);
create index if not exists referrals_referrer_status_idx on public.referrals(referrer_telegram_id, status);
create index if not exists game_sessions_user_created_idx on public.game_sessions(telegram_id, created_at desc);

-- Client-side direct access is intentionally disabled; the API uses the service-role key server-side.
alter table public.profiles enable row level security;
alter table public.coin_ledger enable row level security;
alter table public.referrals enable row level security;
alter table public.game_sessions enable row level security;
alter table public.tasks enable row level security;
alter table public.task_claims enable row level security;

insert into public.tasks(code,title,description,reward) values
('welcome','Welcome to NatThar','Complete your first secure Telegram sign-in.',10),
('invite_friend','Invite a friend','Invite a friend who joins and qualifies.',25)
on conflict (code) do nothing;

-- Atomic ledger credit/debit: balance and ledger are committed together.
create or replace function public.apply_gcoin(
  p_telegram_id text, p_amount bigint, p_entry_type text,
  p_description text, p_idempotency_key text
) returns bigint language plpgsql security definer set search_path = public as $$
declare new_balance bigint;
begin
  if p_amount = 0 then raise exception 'amount cannot be zero'; end if;
  if p_entry_type not in ('game_reward','task_reward','referral_reward','admin_adjustment','game_stake','refund') then
    raise exception 'invalid entry type';
  end if;
  if p_idempotency_key is not null and exists(select 1 from coin_ledger where idempotency_key=p_idempotency_key) then
    select gcoin_balance into new_balance from profiles where telegram_id=p_telegram_id;
    return new_balance;
  end if;
  update profiles set gcoin_balance = gcoin_balance + p_amount
    where telegram_id=p_telegram_id and gcoin_balance + p_amount >= 0
    returning gcoin_balance into new_balance;
  if new_balance is null then raise exception 'profile missing or insufficient balance'; end if;
  insert into coin_ledger(telegram_id,amount,entry_type,description,idempotency_key)
    values(p_telegram_id,p_amount,p_entry_type,coalesce(p_description,''),p_idempotency_key);
  return new_balance;
end; $$;

revoke all on function public.apply_gcoin(text,bigint,text,text,text) from public, anon, authenticated;
grant execute on function public.apply_gcoin(text,bigint,text,text,text) to service_role;
