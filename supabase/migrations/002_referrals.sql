-- NatThar referral registration and qualification. Apply after 001_init.sql.
create or replace function public.register_referral(p_referrer_id text,p_referred_id text)
returns boolean language plpgsql security definer set search_path=public as $$
begin
 if p_referrer_id is null or p_referred_id is null or p_referrer_id=p_referred_id then return false; end if;
 if length(p_referrer_id)>20 or p_referrer_id !~ '^[0-9]+$' or length(p_referred_id)>20 or p_referred_id !~ '^[0-9]+$' then return false; end if;
 if not exists(select 1 from profiles where telegram_id=p_referrer_id) or not exists(select 1 from profiles where telegram_id=p_referred_id) then return false; end if;
 if exists(select 1 from task_claims tc join tasks t on t.id=tc.task_id where tc.telegram_id=p_referred_id and t.code='welcome') then return false; end if;
 insert into referrals(referrer_telegram_id,referred_telegram_id,status)
 values(p_referrer_id,p_referred_id,'pending') on conflict(referred_telegram_id) do nothing;
 return found;
end; $$;
revoke all on function public.register_referral(text,text) from public,anon,authenticated;
grant execute on function public.register_referral(text,text) to service_role;
update public.tasks set is_active=false where code='invite_friend';
create or replace function public.claim_task(p_telegram_id text,p_code text) returns bigint
language plpgsql security definer set search_path=public as $$
declare t tasks%rowtype; new_balance bigint; inviter text;
begin
 if p_code='invite_friend' then raise exception 'task requires referral'; end if;
 select * into t from tasks where code=p_code and is_active=true;
 if not found then raise exception 'task not found'; end if;
 insert into task_claims(task_id,telegram_id,status) values(t.id,p_telegram_id,'approved')
 on conflict(task_id,telegram_id) do nothing;
 if not found then raise exception 'already claimed'; end if;
 new_balance := public.apply_gcoin(p_telegram_id,t.reward,'task_reward','Task reward: '||t.title,'task:'||t.id::text||':'||p_telegram_id);
 if p_code='welcome' then
   update referrals set status='qualified',qualified_at=now()
   where referred_telegram_id=p_telegram_id and status='pending'
   returning referrer_telegram_id into inviter;
   if inviter is not null then
     perform public.apply_gcoin(inviter,25,'referral_reward','Referral reward: friend completed Welcome task','referral:'||p_telegram_id);
   end if;
 end if;
 return new_balance;
end; $$;
revoke all on function public.claim_task(text,text) from public,anon,authenticated;
grant execute on function public.claim_task(text,text) to service_role;
