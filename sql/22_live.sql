begin;
set search_path=jiashi,pg_catalog;
-- NULL marks pre-upgrade rooms. Ballot numbers never repeat within a room.
alter table room add ballot int check(ballot>=0);
alter table room add approvals int not null default 0 check(approvals>=0);
alter table member add last_ballot int;
alter table candidate add draw int check(draw>0);
create unique index candidate_draw on candidate(code,draw) where draw is not null;

create function live_action(u text,b jsonb) returns jsonb language plpgsql
set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; k text:=upper(trim(b->>'code')); r room%rowtype; n int; sid int; yes_count int;
begin
 perform 1 from person where uid=u and not manager for update;
 if not found or exists(select 1 from merchant where uid=u) then raise exception '仅学生可参与选餐';end if;
 if op='create' then
  k:=upper(substr(md5(random()::text||clock_timestamp()::text),1,8));
  insert into room(code,host,phase,ballot) values(k,u,'ready',0);
  insert into member(code,uid) values(k,u);
  return jsonb_build_object('code',k);
 end if;
 select * into r from room where code=k and ballot is not null for update;
 if not found then raise exception '房间不存在';end if;
 if op='again' then
  if r.host<>u or r.phase<>'done' or r.outcome<>'[]'::jsonb then raise exception '无法重新开始';end if;
  delete from candidate where code=k;
  update room set phase='ready',done=false,outcome=null,ballot=ballot+1 where code=k;
 elsif r.done then raise exception '房间已结束';
 elsif op='join' then
  if r.phase<>'ready' then raise exception '已经开始选餐';end if;
  insert into member(code,uid) values(k,u) on conflict do nothing;
 elsif op='cancel' and r.host=u then
  update room set phase='cancelled',done=true,approvals=0 where code=k;
 elsif op='start' and r.host=u and r.phase='ready' then
  if (select count(*) from member where code=k)<2 then raise exception '请等待朋友加入';end if;
  insert into candidate(code,shop_id,draw)
   select k,id,r.ballot+row_number() over(order by random(),id) from shop where listed;
  if not found then raise exception '暂无可选餐厅';end if;
  update room set phase='voting',ballot=ballot+1 where code=k;
 elsif op='ballot' and r.phase='voting' then
  select shop_id into sid from candidate where code=k and draw=r.ballot;
  if (b->>'turn')::int is distinct from r.ballot or (b->>'id')::int is distinct from sid
   then raise exception '餐厅已切换，请刷新';end if;
  if jsonb_typeof(b->'yes') is distinct from 'boolean' then raise exception '请选择想吃或换一家';end if;
  update member set last_ballot=r.ballot where code=k and uid=u and last_ballot is distinct from r.ballot;
  if not found then raise exception '未加入或已投票';end if;
  yes_count:=r.approvals+case when (b->>'yes')::boolean then 1 else 0 end;
  select count(*) into n from member where code=k;
  if exists(select 1 from member where code=k and last_ballot is distinct from r.ballot) then
   update room set approvals=yes_count where code=k;
  elsif yes_count=n then
   update room set phase='done',done=true,approvals=0,
    outcome=(select jsonb_build_array(jsonb_build_object('id',id,'name',name,'price',price,'grade','ok')) from shop where id=sid)
    where code=k;
  elsif exists(select 1 from candidate where code=k and draw=r.ballot+1) then
   update room set ballot=ballot+1,approvals=0 where code=k;
  else
   update room set phase='done',done=true,approvals=0,outcome='[]'::jsonb where code=k;
  end if;
 else raise exception '不允许此操作，请检查房主身份和房间状态';end if;
 return jsonb_build_object('code',k);
end $$;
revoke all on function live_action(text,jsonb) from public;

create or replace function room_list(u text) returns jsonb language sql stable set search_path=jiashi,pg_catalog as $$
 select to_jsonb(array(select case when r.ballot is not null then jsonb_build_object(
 'live',true,'code',r.code,'host',r.host,'phase',r.phase,'done',r.done,'outcome',r.outcome,
 'turn',r.ballot,'voted',coalesce(m.last_ballot=r.ballot,false),
 'current',(select shop_id from candidate where code=r.code and draw=r.ballot),
 'total',(select count(*) from candidate where code=r.code),
 'position',(select count(*) from candidate where code=r.code and draw<=r.ballot),
 'submitted',(select count(*) from member where code=r.code and last_ballot=r.ballot),
 'members',array(select jsonb_build_object('name',p.label) from member x join person p using(uid) where x.code=r.code order by x.uid))
 else
jsonb_build_object('code',r.code,'host',r.host,'done',r.done,'phase',r.phase,'outcome',r.outcome,'budget',m.budget,'choices',(select jsonb_object_agg(shop_id::text,choice) from vote where code=r.code and uid=u),'ids',array(select shop_id from candidate where code=r.code order by shop_id),'members',array(select jsonb_build_object('name',p.label,'voted',exists(select 1 from vote where code=r.code and uid=p.uid)) from member m join person p using(uid) where m.code=r.code order by p.uid),'likes',array(select shop_id from vote where code=r.code and uid=u and liked),'voted',exists(select 1 from vote where code=r.code and uid=u),'wins',case when r.done and phase='legacy' then array(select sid from matches(r.code)) end) end from room r join member m using(code) where m.uid=u order by r.created desc))
$$;
create or replace function act(u text,b jsonb) returns jsonb language plpgsql security definer
set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; who person; sid int; i int:=(b->>'id')::int; r jsonb;
begin
 select * into strict who from person where uid=u;
 select shop_id into sid from merchant where uid=u;
 if (op='create' and not (b ? 'ids')) or op in ('ballot','again') or
    (op in ('join','start','vote','finish','cancel') and exists(
       select 1 from room where code=upper(trim(b->>'code')) and ballot is not null)) then
  return live_action(u,b);
 end if;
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
