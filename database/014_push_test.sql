create table meetung.push_test(id uuid primary key default gen_random_uuid(),device uuid not null references meetung.push_devices(id) on delete cascade,platform text not null,scheduled timestamptz default now()+interval '60 seconds',started timestamptz,status integer,shown timestamptz,no_window boolean);
alter table meetung.push_test enable row level security;
revoke all on meetung.push_test from public,anon,authenticated;
create function public.mt_test(access_key text, target uuid, platform_name text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare r meetung.push_test;
begin
 perform 1 from meetung.push_devices where id=target and locator=sha256(convert_to(access_key,'UTF8')) for update;
 if not found then return null; end if;
 select * into r from meetung.push_test where device=target order by scheduled desc limit 1;
 if platform_name in ('iOS','Android','Web') and (r.id is null or r.scheduled<now()-interval '1 minute') then
 insert into meetung.push_test(device,platform) values(target,platform_name) returning * into r;
 end if;
 return to_jsonb(r)-'id'-'device';
end $$;
create function public.mt_seen(ticket uuid,closed boolean) returns void language sql security definer set search_path='' as $$
 update meetung.push_test set shown=now(),no_window=closed where id=ticket and started is not null and shown is null and scheduled>now()-interval '1 day';
$$;
create function public.mt_run_tests(token text, ticket uuid default null, result integer default null) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from vault.decrypted_secrets where name='mt_cron_v1' and decrypted_secret=token) then return null;end if;
 if ticket is not null then update meetung.push_test set status=result where id=ticket;return null;end if;
 return (with q as(update meetung.push_test set started=now() where scheduled between now()-interval '10 minutes' and now() and started is null returning id,device)
 select jsonb_build_object('keys',(select decrypted_secret::jsonb from vault.decrypted_secrets where name='mt_vapid_v1'),'devices',coalesce(jsonb_agg(jsonb_build_object('id',q.id,'sub',d.subscription)),'[]'::jsonb)) from q join meetung.push_devices d on q.device=d.id);
end $$;
revoke all on function public.mt_test(text,uuid,text),public.mt_seen(uuid,boolean),public.mt_run_tests(text,uuid,integer) from public,anon,authenticated;
grant execute on function public.mt_test(text,uuid,text),public.mt_seen(uuid,boolean) to anon;
grant execute on function public.mt_run_tests(text,uuid,integer) to service_role;
create function meetung.run_due_tests() returns void language plpgsql security definer set search_path='' as $$
begin
 delete from meetung.push_test where scheduled<now()-interval '7 days';
 if exists(select from meetung.push_test where scheduled between now()-interval '10 minutes' and now() and started is null) then
 perform net.http_post(url:='https://ozukgwpljepsnirppuma.supabase.co/functions/v1/meetung-daily',headers:=jsonb_build_object('Content-Type','application/json','x-job',(select decrypted_secret from vault.decrypted_secrets where name='mt_cron_v1')),body:='{"test":true}'::jsonb,timeout_milliseconds:=30000);end if;
end $$;
revoke all on function meetung.run_due_tests() from public,anon,authenticated;
select cron.schedule('meetung-push-test','* * * * *','select meetung.run_due_tests()');