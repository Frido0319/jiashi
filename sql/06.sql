begin;
set search_path=jiashi,pg_catalog;
create or replace function room_list(u text) returns jsonb language sql stable set search_path=jiashi,pg_catalog as $$
 select to_jsonb(array(select jsonb_build_object('code',r.code,'host',r.host,'done',r.done,'phase',r.phase,'outcome',r.outcome,'budget',m.budget,'choices',(select jsonb_object_agg(shop_id::text,choice) from vote where code=r.code and uid=u),'ids',array(select shop_id from candidate where code=r.code order by shop_id),'members',array(select jsonb_build_object('name',p.label,'voted',exists(select 1 from vote where code=r.code and uid=p.uid)) from member m join person p using(uid) where m.code=r.code order by p.uid),'likes',array(select shop_id from vote where code=r.code and uid=u and liked),'voted',exists(select 1 from vote where code=r.code and uid=u),'wins',case when r.done and phase='legacy' then array(select sid from matches(r.code)) end) from room r join member m using(code) where m.uid=u order by r.created desc))
$$;
revoke all on function room_list(text) from public;
create or replace function act(u text,b jsonb) returns jsonb language plpgsql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; k text:=upper(trim(b->>'code')); i int:=(b->>'id')::int; h text; closed boolean; who person; ph text; res jsonb; d1 date; d2 date; q text:='%'||coalesce(b->>'q','')||'%';
begin
 select * into strict who from person where uid=u;
 if op='categories' then return (select jsonb_agg(jsonb_build_object('name',name) order by name) from category);
 elsif op='report' then
  d1:=coalesce(nullif(b->>'from','')::date,date '1900-01-01'); d2:=coalesce(nullif(b->>'to','')::date,current_date);
  if d1>d2 then raise exception '日期区间有误';end if;
  return report_for(u,d1,d2);
 elsif op='reviews' then
  return jsonb_build_object('items',array(select jsonb_build_object('taste',taste,'value',value_score,'service',service,'note',body) from meal join review on meal_id=meal.id where shop_id=i order by posted desc));
 elsif op in ('publish','withdraw') then
  perform 1 from meal where uid=u and id=i for update;
  if not found then raise exception '只能操作自己的评价';end if;
  if op='publish' then insert into review values(i,trim(b->>'body'),now()) on conflict(meal_id) do update set body=excluded.body,posted=now();
  else delete from review where meal_id=i;end if;
 elsif op='save' or op='remove' then
  if not who.manager then raise exception '只允许管理员操作';end if;
  if op='save' then
   if coalesce(length(trim(b->>'area')),0)=0 then raise exception '商圈不能为空';end if;
   insert into category values(trim(b->>'kind')) on conflict do nothing;
  end if;
  if op='remove' then
   if exists(select 1 from shop where id=i and src is not null) then raise exception '原始门店不可删除';end if;
   delete from shop where id=i;
  elsif i is null then
   insert into shop(name,kind,area,price,addr,hours) values(trim(b->>'name'),trim(b->>'kind'),b->>'area',(b->>'price')::numeric,b->>'addr',b->>'hours') returning id into i;
  else
   update shop set name=trim(b->>'name'),kind=trim(b->>'kind'),area=b->>'area',price=(b->>'price')::numeric,addr=b->>'addr',hours=b->>'hours' where id=i;
  end if;
 elsif op='star' then
  delete from star where uid=u and shop_id=i;
  if not found then insert into star values(u,i);end if;
 elsif op='meal' then
  insert into meal(uid,shop_id,day,paid,taste,value_score,service,note) values(u,i,(b->>'day')::date,(b->>'paid')::numeric,(b->>'taste')::int,(b->>'value_score')::int,(b->>'service')::int,trim(b->>'note'));
 elsif op='forget' then
  delete from meal where uid=u and id=i;
  if not found then raise exception '只能删除自己的记录';end if;
 elsif op='create' then
  k:=upper(substr(md5(random()::text||clock_timestamp()::text),1,8));
  insert into room(code,host,phase) values(k,u,'ready');insert into member values(k,u);
  insert into candidate select k,x::int from jsonb_array_elements_text(b->'ids') x;
  if (select count(*) from candidate where code=k) not between 2 and 8 then raise exception '请选 2 至 8 家';end if;
 elsif op in ('join','vote','finish','start','cancel') then
  select host,done,phase into h,closed,ph from room where code=k for update;
  if not found or closed then raise exception '房间不存在或已结束';end if;
  if op='join' then
   if ph<>'ready' then raise exception '已开始投票，不能加入';end if;
   insert into member(code,uid) values(k,u) on conflict do nothing;
  elsif op='vote' then
   if ph<>'voting' then raise exception '请等待房主开始';end if;
   if not exists(select 1 from member where code=k and uid=u) then raise exception '请先加入';end if;
   if jsonb_typeof(b->'choices') is distinct from 'object' or
   (select count(*) from jsonb_object_keys(b->'choices'))<>(select count(*) from candidate where code=k)
   or exists(select 1 from candidate where code=k and coalesce(b->'choices'->>shop_id::text,'missing') !~ '^[0123]$') then raise exception '请为每家店选择意愿';end if;
   update member set budget=nullif(b->>'budget','')::numeric where code=k and uid=u;
   insert into vote(code,uid,shop_id,liked,choice)
   select k,u,c.shop_id,(b->'choices'->>c.shop_id::text)::int>=2,(b->'choices'->>c.shop_id::text)::int from candidate c where c.code=k
    on conflict(code,uid,shop_id) do update set liked=excluded.liked,choice=excluded.choice;
  else
   if h<>u then raise exception '只有房主能操作';end if;
   if op='start' then
    if ph<>'ready' or (select count(*) from member where code=k)<2 then raise exception '等待至少两位成员加入后开始';end if;
    update room set phase='voting' where code=k;
   elsif op='cancel' then update room set phase='cancelled',done=true where code=k;
   else call finish(k);end if;
  end if;
 elsif op='search' then
  if (b->>'lo')::numeric>(b->>'hi')::numeric or least((b->>'lo')::numeric,(b->>'hi')::numeric)<0 then raise exception '价格区间有误';end if;
  return jsonb_build_object('ids',array(select id from shop where (not coalesce((b->>'recent')::boolean,false) or not exists(select 1 from meal where uid=u and shop_id=shop.id and day>=current_date-6)) and (name ilike q or exists(select 1 from dish where shop_id=shop.id and name ilike q)) and (coalesce(length(trim(b->>'kind')),0)=0 or kind=b->>'kind') and ((b->>'lo') is null or price>=(b->>'lo')::numeric) and ((b->>'hi') is null or price<=(b->>'hi')::numeric)));
 elsif op='read' then
  return jsonb_build_object('me',to_jsonb(who),'shops',(select jsonb_agg(to_jsonb(s)||jsonb_build_object('dishes',array(select name from dish where shop_id=s.id order by pos),'origin',(select origin from dish where shop_id=s.id limit 1),'score',t.score,'samples',t.samples,'fav',exists(select 1 from star where uid=u and shop_id=s.id)) order by s.id) from shop s left join summary t on t.shop_id=s.id),
  'meals',array(select to_jsonb(m)||jsonb_build_object('published',(select body from review where meal_id=m.id)) from meal m where uid=u order by day desc,id desc),
  'rooms',jiashi.room_list(u));
 elsif op='rooms' then return jsonb_build_object('rooms',jiashi.room_list(u));
 else raise exception '未知操作';end if;
 return jsonb_build_object('code',k,'id',i);
end $$;
revoke all on function act(text,jsonb),matches(text),price_trace() from public;
revoke all on procedure finish(text) from public;
create or replace function jiashi.api(payload text) returns jsonb language sql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
select jiashi.act(split_part(current_setting('role',true),':',3),payload::jsonb) $$;
grant usage on schema jiashi to public;
grant execute on function jiashi.api(text) to public;
commit;
