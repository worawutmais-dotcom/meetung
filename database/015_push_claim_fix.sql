create or replace function public.mt_run_tests(token text, ticket uuid default null, result integer default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare payload jsonb;
begin
 if not exists(select from vault.decrypted_secrets where name='mt_cron_v1' and decrypted_secret=token) then return null;end if;
 if ticket is not null then update meetung.push_test set status=result where id=ticket;return null;end if;
 with q as(update meetung.push_test set started=now() where scheduled between now()-interval '10 minutes' and now() and started is null returning id,device)
 select jsonb_build_object('keys',(select decrypted_secret::jsonb from vault.decrypted_secrets where name='mt_vapid_v1'),'devices',coalesce(jsonb_agg(jsonb_build_object('id',q.id,'sub',d.subscription)),'[]'::jsonb)) into payload from q join meetung.push_devices d on q.device=d.id;return payload;
end $$;
