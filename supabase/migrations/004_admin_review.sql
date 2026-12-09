-- Admin review flow for user-submitted tasks; admin-created tasks never auto-pay.
alter table public.tasks add column if not exists requires_approval boolean not null default false;
create unique index if not exists one_open_game_challenge_per_user on public.game_challenges(telegram_id) where used_at is null;
create or replace function public.claim_task(p_telegram_id text,p_code text) returns bigint
language plpgsql security definer set search_path=public as $$
declare t tasks%rowtype; new_balance bigint; claim_status text;
begin
 if p_code='invite_friend' then raise exception 'task requires referral'; end if;
 select * into t from tasks where code=p_code and is_active=true;
 if not found then raise exception 'task not found'; end if;
 claim_status:=case when t.requires_approval then 'claimed' else 'approved' end;
 insert into task_claims(task_id,telegram_id,status) values(t.id,p_telegram_id,claim_status)
 on conflict(task_id,telegram_id) do nothing;
 if not found then raise exception 'already claimed'; end if;
 if t.requires_approval then
   select gcoin_balance into new_balance from profiles where telegram_id=p_telegram_id;
   return new_balance;
 end if;
 new_balance:=public.apply_gcoin(p_telegram_id,t.reward,'task_reward','Task reward: '||t.title,'task:'||t.id::text||':'||p_telegram_id);
 if p_code='welcome' then
   update referrals set status='qualified',qualified_at=now()
   where referred_telegram_id=p_telegram_id and status='pending'
   returning referrer_telegram_id into claim_status;
   if claim_status is not null then
     perform public.apply_gcoin(claim_status,25,'referral_reward','Referral reward: friend completed Welcome task','referral:'||p_telegram_id);
   end if;
 end if;
 return new_balance;
end; $$;
revoke all on function public.claim_task(text,text) from public,anon,authenticated;
grant execute on function public.claim_task(text,text) to service_role;

create or replace function public.review_task_claim(p_claim_id uuid,p_approved boolean,p_admin_id text)
returns bigint language plpgsql security definer set search_path=public as $$
declare c task_claims%rowtype; t tasks%rowtype; new_balance bigint;
begin
 select * into c from task_claims where id=p_claim_id for update;
 if not found or c.status<>'claimed' then raise exception 'claim not pending'; end if;
 select * into t from tasks where id=c.task_id;
 if not found then raise exception 'task not found'; end if;
 if p_approved then
   update task_claims set status='approved' where id=c.id;
   new_balance:=public.apply_gcoin(c.telegram_id,t.reward,'task_reward','Approved task: '||t.title||' by admin '||p_admin_id,'task:'||t.id::text||':'||c.telegram_id);
 else
   update task_claims set status='rejected' where id=c.id;
   select gcoin_balance into new_balance from profiles where telegram_id=c.telegram_id;
 end if;
 return new_balance;
end; $$;
revoke all on function public.review_task_claim(uuid,boolean,text) from public,anon,authenticated;
grant execute on function public.review_task_claim(uuid,boolean,text) to service_role;
