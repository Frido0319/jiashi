begin;
set search_path=jiashi,pg_catalog;
do $$
declare k text; u text:='room_tester'; a int; b jsonb; r jsonb;
begin
 insert into person values(u,'建房回归',false);
 k:=act(u,'{"op":"create","ids":[1,2],"budget":92.50}')->>'code';
 if (act(u,'{"op":"rooms"}')->'rooms'->0->>'budget')::numeric is distinct from 92.5 then raise exception 'budget';end if;
 perform act('demo_li',jsonb_build_object('op','join','code',k));
 if (select budget from member where code=k and uid='demo_li') is not null then raise exception 'leak';end if;
 perform act(u,jsonb_build_object('op','start','code',k));
 b:=jsonb_build_object('op','vote','code',k,'choices','{"1":3,"2":3}'::jsonb);
 perform act(u,b||'{"budget":90}');
 perform act('demo_li',b||'{"budget":30}');
 perform act(u,jsonb_build_object('op','finish','code',k));
 if not (select outcome @> '[{"id":2,"grade":"over"},{"id":1,"grade":"ok"}]'::jsonb from room where code=k) then raise exception 'group cap';end if;
 b:='{"op":"apply","mode":"claim","target":3,"note":"测试","phone":"13000000000","contact":"演示"}';
 a:=(act(u,b)->>'id')::int;
 perform act('admin',jsonb_build_object('op','decide','id',a,'state','approved'));
 delete from merchant where uid=u and application_id=a;
 r:=act(u,b);
 if (select count(*) from merchant_application where applicant=u)<>2 then raise exception 'reapply';end if;
end $$;
rollback;
