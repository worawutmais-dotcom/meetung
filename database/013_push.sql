create extension if not exists pg_cron;
create extension if not exists pg_net;
create table meetung.push_devices(id uuid primary key, locator bytea references meetung.personal_backup(locator) on delete cascade, subscription jsonb not null);
create table meetung.due_days(locator bytea primary key references meetung.personal_backup(locator) on delete cascade, upcoming date);
alter table meetung.push_devices enable row level security;
alter table meetung.due_days enable row level security;
revoke all on meetung.push_devices,meetung.due_days from public,anon,authenticated;
select vault.create_secret(encode(extensions.gen_random_bytes(32),'hex'),'mt_cron_v1');
create function public.mt_device(access_key text,device uuid default null,sub jsonb default null,ver uuid default null,due date default null) returns boolean language plpgsql security definer set search_path='' as $$
declare k bytea:=sha256(convert_to(access_key,'UTF8'));
begin
 if not exists(select from meetung.book_pin where locator=k and book='f6c76773-3f63-4aef-8157-dc319f4cc6a6') then return false;end if;
 if ver is not null and exists(select from meetung.personal_backup where locator=k and version=ver) then
 insert into meetung.due_days values(k,due) on conflict(locator) do update set upcoming=excluded.upcoming;
 end if;
 if device is not null then
 if sub is null then delete from meetung.push_devices where id=device and locator=k;
 else
 if length(sub::text)>4096 or coalesce(sub->>'endpoint','') !~ '^https://(fcm[.]googleapis[.]com|([a-z0-9-]+[.])*push[.]apple[.]com|updates[.]push[.]services[.]mozilla[.]com|([a-z0-9-]+[.])*notify[.]windows[.]com)/[a-zA-Z0-9_./:%?=&+-]+$' then return false;end if;
 if (select count(*) from meetung.push_devices)>=25 and not exists(select from meetung.push_devices where id=device) then return false; end if;
 insert into meetung.push_devices values(device,k,sub) on conflict(id) do update set subscription=excluded.subscription where meetung.push_devices.locator=k;
 end if;end if;
 return true;
end $$;
revoke all on function public.mt_device(text,uuid,jsonb,uuid,date) from public,authenticated;
grant execute on function public.mt_device(text,uuid,jsonb,uuid,date) to anon;
create function public.mt_dispatch(token text,candidate text,expired uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare secret text;
begin
 if token is null or not exists(select from vault.decrypted_secrets where name='mt_cron_v1' and decrypted_secret=token) then return null;end if;
 if expired is not null then delete from meetung.push_devices where id=expired;return null;end if;
 perform pg_advisory_xact_lock(7641200);
 select decrypted_secret into secret from vault.decrypted_secrets where name='mt_vapid_v1';
 if secret is null then perform vault.create_secret(candidate,'mt_vapid_v1');secret:=candidate;end if;
 return jsonb_build_object('keys',secret::jsonb,'devices',(select jsonb_agg(jsonb_build_object('id',id,'sub',subscription)) from meetung.push_devices join meetung.due_days using(locator) where upcoming<=(now() at time zone 'Asia/Bangkok')::date+1));
end $$;
revoke all on function public.mt_dispatch(text,text,uuid) from public,anon,authenticated;
grant execute on function public.mt_dispatch(text,text,uuid) to service_role;
select cron.schedule('meetung-daily','0 2 * * *',$job$select net.http_post(url:='https://ozukgwpljepsnirppuma.supabase.co/functions/v1/meetung-daily',headers:=jsonb_build_object('Content-Type','application/json','x-job',(select decrypted_secret from vault.decrypted_secrets where name='mt_cron_v1')),body:='{}'::jsonb,timeout_milliseconds:=30000)$job$);