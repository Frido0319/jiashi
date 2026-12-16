begin;
set search_path=jiashi,pg_catalog;
create or replace function act(u text,b jsonb) returns jsonb language plpgsql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; k text:=upper(trim(b->>'code')); i int:=(b->>'id')::int; h text; closed boolean; who person; res jsonb; q text:='%'||coalesce(b->>'q','')||'%';
begin
 select * into strict who from person where uid=u;
 if op='save' or op='remove' then
  if not who.manager then raise exception '只允许管理员操作';end if;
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
  insert into room(code,host) values(k,u);insert into member values(k,u);
  insert into candidate select k,x::int from jsonb_array_elements_text(b->'ids') x;
  if (select count(*) from candidate where code=k) not between 2 and 8 then raise exception '请选 2 至 8 家';end if;
 elsif op in ('join','vote','finish') then
  select host,done into h,closed from room where code=k for update;
  if not found or closed then raise exception '房间不存在或已结束';end if;
  if op='join' then insert into member values(k,u) on conflict do nothing;
  elsif op='vote' then
   if not exists(select 1 from member where code=k and uid=u) then raise exception '请先加入';end if;
   insert into vote select k,u,c.shop_id,(b->'likes') @> jsonb_build_array(c.shop_id) from candidate c where c.code=k
    on conflict(code,uid,shop_id) do update set liked=excluded.liked;
  else
   if h<>u then raise exception '只有房主能结束投票';end if;
   call finish(k);
  end if;
 elsif op='search' then
  return jsonb_build_object('ids',array(select id from shop where (name ilike q or exists(select 1 from dish where shop_id=shop.id and name ilike q)) and (coalesce(b->>'kind','')='' or kind=b->>'kind') and ((b->>'lo') is null or price>=(b->>'lo')::numeric) and ((b->>'hi') is null or price<=(b->>'hi')::numeric)));
 elsif op='read' then
  return jsonb_build_object('me',to_jsonb(who),'shops',(select jsonb_agg(to_jsonb(s)||jsonb_build_object('dishes',array(select name from dish where shop_id=s.id order by pos),'origin',(select origin from dish where shop_id=s.id limit 1),'score',t.score,'actual',t.actual,'samples',t.samples,'fav',exists(select 1 from star where uid=u and shop_id=s.id)) order by s.id) from shop s left join summary t on t.shop_id=s.id),
  'meals',array(select to_jsonb(m) from meal m where uid=u order by day desc,id desc),
  'rooms',array(select jsonb_build_object('code',r.code,'host',r.host,'done',r.done,'ids',array(select shop_id from candidate where code=r.code order by shop_id),'members',array(select jsonb_build_object('name',p.label,'voted',exists(select 1 from vote where code=r.code and uid=p.uid)) from member m join person p using(uid) where m.code=r.code order by p.uid),'likes',array(select shop_id from vote where code=r.code and uid=u and liked),'voted',exists(select 1 from vote where code=r.code and uid=u),'wins',case when r.done then array(select sid from matches(r.code)) end) from room r join member m using(code) where m.uid=u order by r.created desc),
  'reviews',array(select jsonb_build_object('shop',shop_id,'taste',taste,'value',value_score,'service',service,'note',note) from meal where note<>'' order by id desc));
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
