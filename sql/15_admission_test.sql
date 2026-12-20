begin;
set search_path=jiashi,pg_catalog;
do $$
declare
 b jsonb:='{"op":"apply","mode":"claim","target":1,"note":"课设测试","phone":"13000000000","contact":"测试"}';
 a int; c int; d int; r jsonb; x int; v bigint;
begin
 insert into person values('a1','甲',false),('a2','乙',false);
 a:=(jiashi.act('a1',b)->>'id')::int;
 if jiashi.act('a2','{"op":"applications"}')->'items'<>'[]'::jsonb then raise exception 'privacy';end if;
 r:=jsonb_build_object('op','decide','id',a,'state','approved');
 perform jiashi.act('a1',r||'{"state":"cancelled"}');
 a:=(jiashi.act('a1',b)->>'id')::int;
 perform jiashi.act('admin',jsonb_build_object('op','decide','state','rejected','reason','补资料','id',a));
 a:=(jiashi.act('a1',b)->>'id')::int;
 c:=(jiashi.act('a2',b)->>'id')::int;
 perform jiashi.act('admin',r||jsonb_build_object('id',a));
 if (select count(*) from jiashi.audit_log where application_id=c)<>1 then raise exception 'rollback';end if;
 perform jiashi.act('a2',r||jsonb_build_object('id',c,'state','cancelled'));
 if (jiashi.act('a1','{"op":"read"}')->'me'->>'store')::int is distinct from 1 then raise exception 'owner';end if;
 b:=b||jsonb_build_object('name','测试新店','addr','测试地址','area',(select area from jiashi.shop where id=1),'kind',(select kind from jiashi.shop where id=1));
 d:=(jiashi.act('a1',b||'{"mode":"change","name":"变更测试"}')->>'id')::int;
 perform jiashi.act('admin',r||jsonb_build_object('id',d));
 if not exists(select 1 from jiashi.shop where id=1 and name='变更测试') then raise exception 'change';end if;
 insert into jiashi.meal(uid,shop_id,day,paid,taste,service,value_score,note) values('a2',1,current_date,30,4,4,5,'') returning id into x;
 insert into jiashi.review(meal_id,body,state) values(x,'好吃','approved') returning version_id into v;
 perform jiashi.act('a1',jsonb_build_object('op','reply','id',x,'version',v,'body','谢谢'));
 if jiashi.act('a2','{"op":"reviews","id":1}')->'items'->0->>'reply' is not null then raise exception 'private reply';end if;
 perform jiashi.act('admin',jsonb_build_object('op','replyReview','id',x,'version',v,'revision',1,'state','approved'));
 if jiashi.act('a2','{"op":"reviews","id":1}')->'items'->0->>'reply' is distinct from '谢谢' then raise exception 'reply';end if;
 d:=(jiashi.act('a2',(b-'target')||'{"mode":"new","hours":"09:00-20:00","price":22,"cover":"data:image/jpeg;base64,/9j/2Q=="}')->>'id')::int;
 if exists(select 1 from jiashi.shop where name='测试新店') then raise exception 'early';end if;
 perform jiashi.act('admin',r||jsonb_build_object('id',d));
 if not exists(select 1 from jiashi.shop s join jiashi.merchant m on s.id=m.shop_id where name='测试新店' and uid='a2' and cover is not null) then raise exception 'new';end if;
end $$;
rollback;
