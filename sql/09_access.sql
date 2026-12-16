begin;
set search_path=jiashi,pg_catalog;
do $$
begin
 insert into person values ('test_a','权限测试',false);
 begin
  perform jiashi.act('test_a','{"op":"overview"}');raise exception 'unexpected admin access';
 exception when others then if sqlerrm not like '%只允许管理员%' then raise;end if;end;
 raise notice 'PASS admin access denied';
end $$;
rollback;
