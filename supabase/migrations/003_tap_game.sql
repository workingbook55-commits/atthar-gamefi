-- Server-validated 10-second Tap Challenge. Apply after 002_referrals.sql.
create table if not exists public.game_challenges(
 id uuid primary key default gen_random_uuid(),
 telegram_id text not null references public.profiles(telegram_id) on delete cascade,
 game_code text not null check(game_code='tap'),
 started_at timestamptz not null default now(),
 expires_at timestamptz not null,
 used_at timestamptz
);
create index if not exists game_challenges_user_started on public.game_challenges(telegram_id,started_at desc);
alter table public.game_challenges enable row level security;
create or replace function public.complete_tap_challenge(p_telegram_id text,p_challenge_id uuid,p_taps integer)
returns jsonb language plpgsql security definer set search_path=public as $$
declare c game_challenges%rowtype; reward_amount bigint; new_balance bigint;
begin
 if p_taps<10 or p_taps>150 then raise exception 'invalid tap count'; end if;
 select * into c from game_challenges where id=p_challenge_id and telegram_id=p_telegram_id and game_code='tap' for update;
 if not found or c.expires_at<now() then raise exception 'challenge not valid'; end if;
 if c.used_at is not null then raise exception 'challenge already used'; end if;
 if now()-c.started_at<interval '9 seconds' or now()-c.started_at>interval '30 seconds' then raise exception 'challenge duration invalid'; end if;
 update game_challenges set used_at=now() where id=c.id;
 reward_amount:=least(floor(p_taps/10.0)::bigint,10);
 insert into game_sessions(telegram_id,game_code,score,reward,status) values(p_telegram_id,'tap',p_taps,reward_amount,'completed');
 new_balance:=public.apply_gcoin(p_telegram_id,reward_amount,'game_reward','Tap Challenge: '||p_taps||' taps','game:tap:'||c.id::text);
 return jsonb_build_object('reward',reward_amount,'balance',new_balance);
end; $$;
revoke all on function public.complete_tap_challenge(text,uuid,integer) from public,anon,authenticated;
grant execute on function public.complete_tap_challenge(text,uuid,integer) to service_role;
