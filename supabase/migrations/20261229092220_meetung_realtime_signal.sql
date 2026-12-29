create or replace function meetung.notify_book18() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 perform realtime.send(jsonb_build_object('version',new.version),'changed',
 'mt18:'||encode(sha256(convert_to('signal:'||encode(new.locator,'hex'),'UTF8')),'hex'),false);
 return new;
exception when others then
 raise warning 'meetung realtime notification unavailable';
 return new;
end $$;
revoke all on function meetung.notify_book18() from public,anon,authenticated;
create trigger notify_book18 after insert or update of version on meetung.personal_backup
for each row execute function meetung.notify_book18();