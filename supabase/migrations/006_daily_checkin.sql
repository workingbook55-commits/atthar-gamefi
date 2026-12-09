-- Daily check-in with a bounded streak bonus.
create table if not exists public.daily_checkins(
 id uuid primary key default gen_random_uuid(),
 telegram_id text not null references public.profiles(telegram_id) on delete cascade,
 checkin_date date not null default (now() at time zone 'utc')::date,
 streak integer not null check(streak between 1 and 7),
 reward bigint not null check(reward between 5 and 17),
 created_at timestamptz not null default now(),
 unique(telegram_id,checkin_date)
);
create index if not exists daily_checkins_user_date on public.daily_checkins(telegram_id,checkin_date desc);
alter table public.daily_checkins enable row level security;
create or replace function public.claim_daily_checkin(p_telegram_id text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare today_utc date; last_day date; old_streak integer; new_streak integer; reward_amount bigint; new_balance bigint;
begin
 today_utc:=(now() at time zone 'utc')::date;
 perform 1 from profiles where telegram_id=p_telegram_id for update;
 if not found then raise exception 'profile not found'; end if;
 select checkin_date,streak into last_day,old_streak from daily_checkins where telegram_id=p_telegram_id order by checkin_date desc limit 1;
 if last_day=today_utc then raise exception 'already claimed today'; end if;
 if last_day=today_utc-1 then new_streak:=least(coalesce(old_streak,0)+1,7); else new_streak:=1; end if;
 reward_amount:=5+(new_streak-1)*2;
 insert into daily_checkins(telegram_id,checkin_date,streak,reward) values(p_telegram_id,today_utc,new_streak,reward_amount);
 new_balance:=public.apply_gcoin(p_telegram_id,reward_amount,'task_reward','Daily check-in reward • streak day '||new_streak,'daily:'||p_telegram_id||':'||today_utc::text);
 return jsonb_build_object('reward',reward_amount,'balance',new_balance,'streak',new_streak,'checkin_date',today_utc);
end; $$;
revoke all on function public.claim_daily_checkin(text) from public,anon,authenticated;
grant execute on function public.claim_daily_checkin(text) to service_role;
