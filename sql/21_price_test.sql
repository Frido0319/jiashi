begin;
set search_path=jiashi,pg_catalog;
do $$
declare k text; u text:='price_test_a'; v text:='price_test_b'; d jiashi.dish%rowtype;
begin
 insert into jiashi.person(uid,label) values(u,'预算检查甲'),(v,'预算检查乙');
 k:=jiashi.act(u,'{"op":"create","ids":[1,2]}')->>'code';
 perform jiashi.act(v,jsonb_build_object('op','join','code',k));
 perform jiashi.act(u,jsonb_build_object('op','start','code',k));
 begin
  perform jiashi.act(v,jsonb_build_object('op','vote','code',k,'budget',12.345,'choices','{"1":3,"2":2}'::jsonb));
  raise exception 'unexpected vote';
 exception when raise_exception then
  if sqlerrm not like '%预算%' then raise;end if;
 end;
 if exists(select 1 from jiashi.vote where code=k) then raise exception 'partial vote';end if;
 select * into strict d from jiashi.dish where shop_id=5 and pos=1;
 perform jiashi.act('admin',jsonb_build_object('op','dishSave','id',5,'pos',1,'revision',d.revision,'name',d.name,'price',d.unit_price,'unit',d.unit));
 if not exists(select 1 from jiashi.dish where shop_id=5 and pos=1 and origin=d.origin) then raise exception 'source lost';end if;
 perform jiashi.act('admin',jsonb_build_object('op','dishSave','id',5,'pos',1,'revision',d.revision+1,'name',d.name,'price',d.unit_price+1,'unit',d.unit));
 if not exists(select 1 from jiashi.dish where shop_id=5 and pos=1 and origin='门店维护') then raise exception 'source stale';end if;
end $$;
rollback;
