begin;
set search_path=jiashi,pg_catalog;
do $$
declare r jsonb; x int; v bigint;
begin
 if jsonb_array_length(act('demo_zhang','{"op":"read"}')->'shops')<>10 then raise exception 'count';end if;
 perform act('demo_owner',jsonb_build_object('op','storeSave','id',2,'name',(select name from shop where id=2),'addr',(select addr from shop where id=2),'hours','10:00-21:00','price',38));
 if not exists(select 1 from shop where id=2 and price=38) then raise exception 'profile';end if;
 perform act('demo_owner',jsonb_build_object('op','dishSave','id',2,'pos',1,'name','测试菜','revision',(select revision from dish where shop_id=2 and pos=1),'price',15,'unit','份'));
 insert into meal(uid,shop_id,day,paid,taste,service,value_score,note) values ('demo_li',2,current_date,24,5,4,3,'private') returning id into x;
 perform act('demo_li',jsonb_build_object('op','publish','id',x,'body','公开测试'));
 r:=act('demo_owner','{"op":"storeRead","id":2}');
 if (r->>'count')::int<>0 then raise exception 'pending';end if;
 select version_id into v from review where meal_id=x;
 perform act('admin',jsonb_build_object('op','moderate','id',x,'version',v,'state','approved'));
 r:=act('demo_owner','{"op":"storeRead","id":2}');
 if not (r @> '{"count":1,"score":4,"taste":5,"service":4,"value":3}'::jsonb) then raise exception 'score %',r;end if;
 perform act('demo_li',jsonb_build_object('op','withdraw','id',x));
 if (act('demo_owner','{"op":"storeRead","id":2}')->>'count')::int<>0 then raise exception 'withdraw';end if;
 raise notice 'PASS profile dishes rating moderation withdrawal';
end $$;
rollback;
