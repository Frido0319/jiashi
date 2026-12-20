begin;
set search_path=jiashi,pg_catalog;
-- 保留照片编辑时的来源，仅替换实际改变了价格、单位或菜名的旧标签。
create or replace function dish_price_source() returns trigger language plpgsql
set search_path=jiashi,pg_catalog,pg_temp as $$
begin
 if new.origin=old.origin and (new.unit_price is distinct from old.unit_price
    or new.unit is distinct from old.unit or new.name is distinct from old.name) then
  new.origin:='门店维护';
 end if;
 return new;
end $$;
drop trigger if exists dish_price_source_update on dish;
create trigger dish_price_source_update before update on dish
for each row execute function dish_price_source();

-- 延续 16 号入口，投票与建房共用 room_budget 校验。
create or replace function act(u text,b jsonb) returns jsonb language plpgsql security definer
set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; who person; sid int; i int:=(b->>'id')::int; r jsonb;
begin
 select * into strict who from person where uid=u;
 select shop_id into sid from merchant where uid=u;
 if op='applications' then
  return jsonb_build_object('items',array(select to_jsonb(a)||jsonb_build_object('label',p.label)
   from merchant_application a join person p on p.uid=a.applicant where who.manager or a.applicant=u order by a.id desc),
   'taken',array(select shop_id from merchant));
 elsif op='apply' then
  if who.manager then raise exception '管理员不能申请入驻';end if;
  perform 1 from person where uid=u for update;
  return apply_store(u,b);
 elsif op='decide' then return decide_store(u,b);
 elsif op='reply' then
  if sid is null or not exists(select 1 from meal join review on meal_id=meal.id where meal.id=i and shop_id=sid and state='approved' and version_id=(b->>'version')::bigint)
  then raise exception '只能回复本店已公开的评价';end if;
  insert into review_reply(meal_id,owner_uid,body) values(i,u,trim(b->>'body'))
  on conflict(meal_id) do update set owner_uid=u,body=excluded.body,state='pending',revision=review_reply.revision+1;
  return '{}'::jsonb;
 elsif op in ('replyQueue','replyReview') then
  if not who.manager then raise exception '只允许管理员操作';end if;
  if op='replyQueue' then
   return jsonb_build_object('items',array(select to_jsonb(x)||jsonb_build_object('name',s.name,'note',v.body,'version',v.version_id)
    from review_reply x join review v using(meal_id) join meal m on m.id=x.meal_id join shop s on s.id=m.shop_id
    where x.state='pending' and v.state='approved' order by x.meal_id));
  end if;
  update review_reply set state=b->>'state' where meal_id=i and state='pending' and revision=(b->>'revision')::int
   and b->>'state' in ('approved','rejected') and exists(select 1 from review where meal_id=i and version_id=(b->>'version')::bigint and state='approved');
  if not found then raise exception '回复已变化，请刷新';end if;
  return '{}'::jsonb;
 elsif op='reviews' then
  return jsonb_build_object('items',array(select jsonb_build_object('id',m.id,'version',v.version_id,'taste',taste,'value',value_score,'service',service,'note',v.body,
   'reply',case when x.state='approved' or sid=i then x.body end,'replyState',case when sid=i then x.state end)
   from meal m join review v on v.meal_id=m.id left join review_reply x on x.meal_id=m.id
   where v.state='approved' and m.shop_id=i and exists(select 1 from shop where id=i and listed is true) order by v.posted desc));
 elsif op='storeRead' then
  return storefront(u,b)||jsonb_build_object('favorites',(select count(*) from star where shop_id=sid),
   'likes',(select count(*) from vote where shop_id=sid and liked is true));
 elsif op='read' then
  return jsonb_build_object('history', (select jsonb_object_agg(id::text,name) from shop where listed is false and (id in (select shop_id from meal where uid=u) or id in (select shop_id from candidate join member using(code) where uid=u))), 'me',to_jsonb(who)||jsonb_build_object('store',(select shop_id from merchant where uid=u)),'shops',(select jsonb_agg(to_jsonb(s)||jsonb_build_object('taken',exists(select 1 from merchant where shop_id=s.id),'dishes',array(select name from dish where shop_id=s.id order by pos),'origin',(select origin from dish where shop_id=s.id limit 1),'score',t.score,'samples',t.samples,'fav',exists(select 1 from star where uid=u and shop_id=s.id)) order by s.id) from shop s left join summary t on t.shop_id=s.id where s.listed is true),
  'meals',array(select to_jsonb(m)||jsonb_build_object('published',(select body from review where meal_id=m.id),'reviewState',(select state from review where meal_id=m.id),'reason',(select reason from review where meal_id=m.id)) from meal m where uid=u order by day desc,id desc),
  'rooms',jiashi.room_list(u));
 end if;
 if who.manager and op in ('meal','forget','cancel','star','publish','withdraw','create','join','start','vote','finish','report') then raise exception '管理员不可参与学生业务';end if;
 if op in ('meal','forget','cancel','star','publish','withdraw','create','join','start','vote','finish') then
  perform 1 from person where uid=u for update;
 end if;
 if op='vote' then perform room_budget(b->>'budget');end if;
 if op='create' then
  r:=act_v1(u,b);
  update member set budget=room_budget(b->>'budget') where code=r->>'code' and uid=u;
  if not found then raise exception '房主记录不存在';end if;
  return r;
 end if;
 return act_v1(u,b);
end $$;
commit;
