-- Energy regeneration and leaderboard rankings.
alter table public.profiles
 add column if not exists energy integer not null default 100 check(energy between 0 and 100),
 add column if not exists energy_updated_at timestamptz not null default now();

create or replace function public.start_tap_challenge(p_telegram_id text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare p profiles%rowtype; gained integer; remaining integer; challenge_id uuid; started timestamptz;
begin
 select * into p from profiles where telegram_id=p_telegram_id for update;
 if not found then raise exception 'player profile not found'; end if;
 if exists(select 1 from game_challenges where telegram_id=p_telegram_id and used_at is null and expires_at>now()) then
   raise exception 'active challenge already exists';
 end if;
 gained:=floor(extract(epoch from (now()-p.energy_updated_at))/300)::integer;
 remaining:=least(100,p.energy+greatest(0,gained));
 if remaining<5 then
   update profiles set energy=remaining,energy_updated_at=case when remaining=100 then now() else energy_updated_at+make_interval(secs=>greatest(0,gained)*300) end where telegram_id=p_telegram_id;
   raise exception 'not enough energy';
 end if;
 remaining:=remaining-5;
 update profiles set energy=remaining,energy_updated_at=case when remaining=100 then now() else p.energy_updated_at+make_interval(secs=>greatest(0,gained)*300) end where telegram_id=p_telegram_id;
 delete from game_challenges where telegram_id=p_telegram_id and used_at is null and expires_at<=now();
 insert into game_challenges(telegram_id,game_code,expires_at) values(p_telegram_id,'tap',now()+interval '30 seconds')
 returning id,started_at into challenge_id,started;
 return jsonb_build_object('challenge_id',challenge_id,'energy',remaining,'started_at',started);
end; $$;
revoke all on function public.start_tap_challenge(text) from public,anon,authenticated;
grant execute on function public.start_tap_challenge(text) to service_role;

create or replace function public.get_referral_leaderboard()
returns table(telegram_id text,username text,first_name text,referral_count bigint)
language sql security definer set search_path=public as $$
 select p.telegram_id,p.username,p.first_name,count(r.id)::bigint as referral_count
 from profiles p join referrals r on r.referrer_telegram_id=p.telegram_id and r.status='qualified'
 group by p.telegram_id,p.username,p.first_name
 order by count(r.id) desc,p.created_at asc
 limit 50;
$$;
revoke all on function public.get_referral_leaderboard() from public,anon,authenticated;
grant execute on function public.get_referral_leaderboard() to service_role;
