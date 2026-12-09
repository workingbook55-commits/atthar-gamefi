-- Additional energy-based games. No GCOIN stake or cash-out is used.
create or replace function public.spend_energy(p_telegram_id text,p_cost integer)
returns integer language plpgsql security definer set search_path=public as $$
declare p profiles%rowtype; gained integer; available integer;
begin
 if p_cost<1 or p_cost>100 then raise exception 'invalid energy cost'; end if;
 select * into p from profiles where telegram_id=p_telegram_id for update;
 if not found then raise exception 'profile not found'; end if;
 gained:=floor(extract(epoch from (now()-p.energy_updated_at))/300)::integer;
 available:=least(100,p.energy+greatest(0,gained));
 if available<p_cost then raise exception 'not enough energy'; end if;
 available:=available-p_cost;
 update profiles set energy=available,energy_updated_at=case when available=100 then now() else p.energy_updated_at+make_interval(secs=>greatest(0,gained)*300) end where telegram_id=p_telegram_id;
 return available;
end; $$;
revoke all on function public.spend_energy(text,integer) from public,anon,authenticated;
grant execute on function public.spend_energy(text,integer) to service_role;

create or replace function public.play_lucky_spin(p_telegram_id text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare remaining integer; roll numeric; prize bigint; sid uuid; balance bigint;
begin
 remaining:=public.spend_energy(p_telegram_id,10);
 roll:=random()*100;
 prize:=case when roll<40 then 0 when roll<75 then 2 when roll<93 then 5 when roll<99 then 10 else 25 end;
 insert into game_sessions(telegram_id,game_code,score,reward,status) values(p_telegram_id,'spin',roll::integer,prize,'completed') returning id into sid;
 if prize>0 then balance:=public.apply_gcoin(p_telegram_id,prize,'game_reward','Lucky Spin reward','game:spin:'||sid::text);
 else select gcoin_balance into balance from profiles where telegram_id=p_telegram_id; end if;
 return jsonb_build_object('reward',prize,'energy',remaining,'balance',balance,'roll',roll::integer);
end; $$;
revoke all on function public.play_lucky_spin(text) from public,anon,authenticated;
grant execute on function public.play_lucky_spin(text) to service_role;

create or replace function public.play_mines(p_telegram_id text,p_choice integer)
returns jsonb language plpgsql security definer set search_path=public as $$
declare remaining integer; safe_tile integer; prize bigint; sid uuid; balance bigint;
begin
 if p_choice<1 or p_choice>3 then raise exception 'invalid tile choice'; end if;
 remaining:=public.spend_energy(p_telegram_id,8);
 safe_tile:=floor(random()*3)::integer+1;
 prize:=case when p_choice=safe_tile then 12 else 0 end;
 insert into game_sessions(telegram_id,game_code,score,reward,status) values(p_telegram_id,'mines',case when prize>0 then 1 else 0 end,prize,'completed') returning id into sid;
 if prize>0 then balance:=public.apply_gcoin(p_telegram_id,prize,'game_reward','Mines safe tile reward','game:mines:'||sid::text);
 else select gcoin_balance into balance from profiles where telegram_id=p_telegram_id; end if;
 return jsonb_build_object('reward',prize,'energy',remaining,'balance',balance,'selected_tile',p_choice,'safe_tile',safe_tile);
end; $$;
revoke all on function public.play_mines(text,integer) from public,anon,authenticated;
grant execute on function public.play_mines(text,integer) to service_role;

create or replace function public.play_rocket(p_telegram_id text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare remaining integer; roll numeric; prize bigint; sid uuid; balance bigint;
begin
 remaining:=public.spend_energy(p_telegram_id,12);
 roll:=random()*100;
 prize:=case when roll<55 then 0 when roll<85 then 3 when roll<97 then 8 else 20 end;
 insert into game_sessions(telegram_id,game_code,score,reward,status) values(p_telegram_id,'rocket',roll::integer,prize,'completed') returning id into sid;
 if prize>0 then balance:=public.apply_gcoin(p_telegram_id,prize,'game_reward','Rocket flight reward','game:rocket:'||sid::text);
 else select gcoin_balance into balance from profiles where telegram_id=p_telegram_id; end if;
 return jsonb_build_object('reward',prize,'energy',remaining,'balance',balance,'flight',roll::integer);
end; $$;
revoke all on function public.play_rocket(text) from public,anon,authenticated;
grant execute on function public.play_rocket(text) to service_role;
