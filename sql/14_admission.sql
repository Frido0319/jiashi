begin;
set search_path=jiashi,pg_catalog;
alter table shop add column cover text check(length(cover)<=85000 and cover ~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+=*$');
update shop s set cover=m.cover from merchant m where m.shop_id=s.id and m.cover is not null;
alter table merchant drop column cover;
create table merchant_application(
 id int generated always as identity primary key,
 applicant text not null references person(uid),
 mode text not null check(mode in ('claim','new','change')),
 target int references shop(id),
 original jsonb,
 details jsonb not null,
 contact varchar(40) not null check(length(trim(contact))>0),
 phone varchar(11) not null check(phone ~ '^1[0-9]{10}$'),
 note varchar(300) not null check(length(trim(note))>0),
 state text not null default 'pending' check(state in ('pending','approved','rejected','cancelled')),
 reason varchar(200),
 reviewer text references person(uid),
 submitted timestamptz not null default now(),
 resolved timestamptz,
 check(mode='new' or target is not null),
 check(state<>'approved' or target is not null),
 check((state='pending')=(resolved is null)),
 check((state in ('approved','rejected'))=(reviewer is not null)),
 check(reviewer<>applicant),
 check(state<>'rejected' or coalesce(length(trim(reason)),0)>0)
);
create unique index one_open_request on merchant_application(applicant) where state='pending';
create index admission_queue on merchant_application(state,submitted);
create index admission_history on merchant_application(applicant,id);
alter table merchant add column application_id int unique references merchant_application(id);
alter table merchant add column bound_at timestamptz;
create table audit_log(
 id bigint generated always as identity primary key,
 application_id int not null references merchant_application(id),
 actor text not null references person(uid),
 state text not null,
 happened timestamptz not null default clock_timestamp()
);
create function trace_admission() returns trigger language plpgsql
set search_path=jiashi,pg_catalog,pg_temp as $$
begin
 insert into audit_log(application_id,actor,state) values(new.id,coalesce(new.reviewer,new.applicant),new.state);
 return new;
end $$;
create trigger admission_trace after insert or update of state on merchant_application
for each row execute procedure trace_admission();

create function identity_fields(s shop) returns jsonb language sql stable as $$
 select jsonb_build_object('name',s.name,'addr',s.addr,'kind',s.kind,'area',s.area) $$;

create function apply_store(u text,b jsonb) returns jsonb language plpgsql
set search_path=jiashi,pg_catalog,pg_temp as $$
declare
 m text:=b->>'mode'; i int; x int; old_data jsonb; d jsonb;
 n text:=trim(b->>'name'); a text:=trim(b->>'addr'); h text:=trim(b->>'hours');
begin
 if coalesce(m,'') not in ('claim','new','change') or
    (m='change')<>exists(select 1 from merchant where uid=u)
 then raise exception '当前身份不能提交该申请';end if;
 if exists(select 1 from merchant_application where applicant=u and state='pending')
 then raise exception '已有待审核申请';end if;
 if coalesce(trim(b->>'phone'),'') !~ '^1[0-9]{10}$'
 or coalesce(length(trim(b->>'note')),0) not between 1 and 300
 or coalesce(length(trim(b->>'contact')),0) not between 1 and 40
 then raise exception '请核对联系人、11 位手机号和申请说明';end if;
 if m<>'new' then
  i:=(b->>'target')::int;
  select identity_fields(s) into old_data from shop s where id=i and listed is true for update;
  if not found or (m='claim' and exists(select 1 from merchant where shop_id=i))
   or (m='change' and not exists(select 1 from merchant where uid=u and shop_id=i))
  then raise exception '不可认领或变更该门店';end if;
 elsif b->>'target' is not null then raise exception '新店不能指定已有门店';end if;
 if m='claim' then d:=old_data;
 else
  if coalesce(length(n),0) not between 1 and 100 or coalesce(length(a),0) not between 1 and 160
   or not exists(select 1 from shop where listed is true and area=b->>'area')
   or not exists(select 1 from category where name=b->>'kind')
  then raise exception '请核对店名、地址、分类和商圈';end if;
  if exists(select 1 from shop where name=n and id is distinct from i)
  then raise exception '店名已存在，请先查找并认领';end if;
  d:=jsonb_build_object('name',n,'addr',a,'area',b->>'area','kind',b->>'kind');
  if m='change' and d=old_data then raise exception '门店资料没有变化';end if;
  if m='new' then
   if coalesce(length(h),0) not between 1 and 100 or coalesce((b->>'price')::numeric,0) not between 0.01 and 999999.99
    or coalesce(length(b->>'cover'),0) not between 20 and 85000 or b->>'cover' !~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+=*$'
   then raise exception '请检查营业时间、人均价格及封面照片';end if;
   d:=d||jsonb_build_object('hours',h,'price',(b->>'price')::numeric,'cover',b->>'cover');
  end if;
 end if;
 insert into merchant_application(applicant,mode,target,original,details,contact,phone,note)
 values(u,m,i,old_data,d,trim(b->>'contact'),trim(b->>'phone'),trim(b->>'note')) returning id into x;
 return jsonb_build_object('id',x);
end $$;

create function decide_store(u text,b jsonb) returns jsonb language plpgsql
set search_path=jiashi,pg_catalog,pg_temp as $$
declare r merchant_application; d jsonb; i int; outcome text:=b->>'state'; why text:=trim(b->>'reason'); current_data jsonb;
begin
 select * into r from merchant_application where id=(b->>'id')::int for update;
 if not found or r.state<>'pending' then raise exception '申请不存在或已处理';end if;
 if outcome='cancelled' then
  if r.applicant<>u then raise exception '只能撤回自己的申请';end if;
 elsif outcome in ('approved','rejected') then
  if r.applicant=u or not exists(select 1 from person where uid=u and manager)
  then raise exception '只允许其他管理员审核';end if;
  if outcome='rejected' and coalesce(length(why),0) not between 1 and 200 then raise exception '请填写驳回原因';end if;
 else raise exception '审核状态无效';end if;
 i:=r.target; d:=r.details;
 if outcome='approved' then
  perform 1 from person where uid=r.applicant and manager is false for update;
  if not found then raise exception '申请人身份已变化';end if;
  if r.mode<>'change' and exists(select 1 from member join room using(code) where uid=r.applicant and phase in ('ready','voting')) then raise exception '请申请人先完成进行中的选餐';end if;
  if r.mode<>'new' then
   select identity_fields(s) into current_data from shop s where id=i and listed is true for update;
   if not found or current_data is distinct from r.original then raise exception '门店信息已变化，请驳回后重新申请';end if;
  end if;
  if r.mode='change' then
   if not exists(select 1 from merchant where uid=r.applicant and shop_id=i) then raise exception '绑定已变化';end if;
   update shop set name=d->>'name',kind=d->>'kind',area=d->>'area',addr=d->>'addr' where id=i;
  else
   if exists(select 1 from merchant where uid=r.applicant or shop_id=i) then raise exception '账号或店铺已绑定，请驳回申请';end if;
   if r.mode='new' then
    insert into shop(name,kind,area,addr,hours,price,cover)
     values(d->>'name',d->>'kind',d->>'area',d->>'addr',d->>'hours',(d->>'price')::numeric,d->>'cover') returning id into i;
   end if;
   insert into merchant(uid,shop_id,application_id,bound_at) values(r.applicant,i,r.id,now());
  end if;
 end if;
 update merchant_application set state=outcome,target=i,resolved=now(),
 reviewer=case when outcome<>'cancelled' then u end,reason=case when outcome='rejected' then why end where id=r.id;
 return jsonb_build_object('id',r.id,'target',i);
end $$;

create table review_reply(
 meal_id int primary key references review(meal_id) on delete cascade,
 owner_uid text not null references person(uid),
 body varchar(240) not null check(length(trim(body))>0),
 state text not null default 'pending' check(state in ('pending','approved','rejected')),
 revision int not null default 1
);
alter function act(text,jsonb) rename to act_v1;
revoke all on function act_v1(text,jsonb) from public;
create or replace function storefront(u text,b jsonb) returns jsonb language plpgsql security definer
set search_path=jiashi,pg_catalog,pg_temp as $$
declare i int; cost numeric; title text:=trim(b->>'name'); ad text:=trim(b->>'addr'); hours_text text:=trim(b->>'hours');
begin
 select shop_id into i from merchant where uid=u for update;
 if i is null or i is distinct from (b->>'id')::int or not exists(select 1 from shop where id=i and listed is true)
 then raise exception '只允许管理已绑定的门店';end if;
 if b->>'op'='storeSave' then
  if coalesce(length(title),0) not between 1 and 100
     or coalesce(length(hours_text),0) not between 1 and 100 then raise exception '请填写店名和营业时间';end if;
  cost:=nullif(b->>'price','')::numeric;
  if cost is not null and (cost<=0 or cost>999999.99 or cost<>round(cost,2) or cost::text='NaN') then raise exception '人均须为正数，最多两位小数';end if;
  if exists(select 1 from shop where name=title and id<>i) then raise exception '店名已存在';end if;
  if not exists(select 1 from shop where id=i and trim(name)=title and trim(addr) is not distinct from ad) then raise exception '店名及地址请提交变更申请';end if;
  update shop set hours=hours_text,price=cost where id=i;
  if b ? 'cover' then update shop set cover=nullif(b->>'cover','') where id=i;end if;
 end if;
 return (select jsonb_build_object('count',count(*),'score',round(avg((taste+value_score+service)/3.0),1),
 'taste',round(avg(taste),1),'value',round(avg(value_score),1),'service',round(avg(service),1))
 from meal join review on meal_id=meal.id where shop_id=i and state='approved');
end $$;

create function act(u text,b jsonb) returns jsonb language plpgsql security definer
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
 return act_v1(u,b);
end $$;
revoke all on function act(text,jsonb),apply_store(text,jsonb),decide_store(text,jsonb),trace_admission(),identity_fields(shop) from public;
create or replace function jiashi.api(payload text) returns jsonb language sql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
select jiashi.act(split_part(current_setting('role',true),':',3),payload::jsonb) $$;
commit;
