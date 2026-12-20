begin;
set search_path=jiashi,pg_catalog;
-- Keep historical links and user-created shops intact on upgrades.
alter table shop add column listed boolean not null default true;
update shop set listed=false where id between 11 and 215 and src like 'https://www.dianping.com/shop/%';
create table merchant(
 uid text primary key references person(uid),
 shop_id int not null unique references shop(id),
 cover text check(length(cover)<=85000 and cover ~ '^data:image/jpeg;base64,[A-Za-z0-9+/]+=*$')
);
create function storefront(u text,b jsonb) returns jsonb language plpgsql security definer
set search_path=jiashi,pg_catalog,pg_temp as $$
declare i int; cost numeric; title text:=trim(b->>'name'); ad text:=trim(b->>'addr'); hours_text text:=trim(b->>'hours');
begin
 select shop_id into i from merchant where uid=u for update;
 if i is null or i is distinct from (b->>'id')::int or not exists(select 1 from shop where id=i and listed is true)
 then raise exception '只允许管理已绑定的门店';end if;
 if b->>'op'='storeSave' then
  if coalesce(length(title),0) not between 1 and 100 or coalesce(length(ad),0) not between 1 and 160
     or coalesce(length(hours_text),0) not between 1 and 100 then raise exception '请填写店名、详细地址和营业时间';end if;
  cost:=nullif(b->>'price','')::numeric;
  if cost is not null and (cost<=0 or cost>999999.99 or cost<>round(cost,2) or cost::text='NaN') then raise exception '人均须为正数，最多两位小数';end if;
  if exists(select 1 from shop where name=title and id<>i) then raise exception '店名已存在';end if;
  update shop set name=title,addr=ad,hours=hours_text,price=cost where id=i;
  if b ? 'cover' then update merchant set cover=nullif(b->>'cover','') where uid=u;end if;
 end if;
 return (select jsonb_build_object('count',count(*),'score',round(avg((taste+value_score+service)/3.0),1),
 'taste',round(avg(taste),1),'value',round(avg(value_score),1),'service',round(avg(service),1))
 from meal join review on meal_id=meal.id where shop_id=i and state='approved');
end $$;
revoke all on function storefront(text,jsonb) from public;
create or replace function manage(u text,b jsonb) returns jsonb language plpgsql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op';i int:=(b->>'id')::int; j int:=(b->>'pos')::int; nm text:=trim(b->>'name');
 cost numeric;un text:=trim(b->>'unit');pic text;d1 date;d2 date;item dish%rowtype; v text:=b->>'state';
begin
 if not exists(select 1 from person where uid=u and manager)
    and not (op in ('dishSave','dishDelete') and exists(select 1 from merchant where uid=u and shop_id=i)) then raise exception '只允许管理员操作';end if;
 if op='overview' then
  d1:=coalesce(nullif(b->>'from','')::date,date '1900-01-01');d2:=coalesce(nullif(b->>'to','')::date,current_date);
  if d1>d2 then raise exception '开始日期不能晚于结束日期';end if;
  return overview(d1,d2) || jsonb_build_object(
    'stores',(select count(*) from shop where listed is true),
    'dishes',(select count(*) from dish d join shop s on d.shop_id=s.id where s.listed is true),
    'priced',(select count(d.unit_price) from dish d join shop s on d.shop_id=s.id where s.listed is true),
    'kinds',array(select jsonb_build_array(kind,count(*)) from shop where listed is true group by kind order by count(*) desc,kind limit 6));
 elsif op='queue' then
  return jsonb_build_object('list',array(select jsonb_build_object('id',m.id,'version',r.version_id,'shop',s.name,'body',r.body,'state',r.state,'reason',r.reason,'posted',r.posted,'score',round((taste+service+value_score)/3.0,1))
   from review r join meal m on r.meal_id=m.id join shop s on m.shop_id=s.id order by r.posted desc));
 elsif op='moderate' then
  if v is null or v not in ('approved','rejected') then raise exception '审核结果有误'; end if;
  if v='rejected' and coalesce(length(trim(b->>'reason')),0)=0 then raise exception '请填写退回原因';end if;
  update review set state=v,reason=case when v='rejected' then trim(b->>'reason') end,moderator=u,moderated_at=now()
  where meal_id=i and version_id=(b->>'version')::bigint and state='pending';
  if not found then raise exception '短评已变更，请刷新后重试';end if;
 elsif op in ('dishSave','dishDelete') then
  perform 1 from shop where id=i for update;
  if not found then raise exception '门店不存在';end if;
  if j is null or j not between 1 and 3 then raise exception '每店最多三道菜';end if;
  select * into item from dish where shop_id=i and pos=j;
  if coalesce(item.revision,0) is distinct from (b->>'revision')::int then raise exception '菜品已变更，请重新打开';end if;
  if op='dishDelete' then
   delete from dish where shop_id=i and pos=j;
   if not found then raise exception '菜品不存在';end if;
  else
   if coalesce(length(nm),0) not between 1 and 80 then raise exception '菜名须为 1 至 80 个字';end if;
   if exists(select 1 from dish where shop_id=i and name=nm and pos<>j) then raise exception '该店已有同名菜品';end if;
   cost:=nullif(b->>'price','')::numeric;
   if cost is not null and (cost<=0 or cost>9999999.99 or cost<>round(cost,2) or cost::text='NaN') then raise exception '单价须为正数，最多两位小数';end if;
   if cost is not null and coalesce(length(un),0)=0 then raise exception '请填写计价单位';end if;
   pic:=case when b ? 'photo' then nullif(b->>'photo','') else item.photo end;
   if pic is not null and (length(pic)>85000 or pic !~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/]+=*$') then raise exception '图片格式或大小不符合要求';end if;
   insert into dish(shop_id,pos,name,origin,unit_price,unit,photo,revision)
   values(i,j,nm,case when nm=item.name then item.origin else '门店维护' end,cost,un,pic,coalesce(item.revision,0)+1)
   on conflict(shop_id,pos) do update set name=excluded.name,origin=excluded.origin,unit_price=excluded.unit_price,unit=excluded.unit,photo=excluded.photo,revision=excluded.revision;
  end if;
 else raise exception '未知管理操作';end if;
 return jsonb_build_object('saved',true);
end $$;
revoke all on function manage(text,jsonb) from public;
create or replace function act(u text,b jsonb) returns jsonb language plpgsql security definer set search_path=jiashi,pg_catalog,pg_temp as $$
declare op text:=b->>'op'; k text:=upper(trim(b->>'code')); i int:=(b->>'id')::int; h text; closed boolean; who person; ph text; res jsonb; d1 date; d2 date; q text:='%'||coalesce(b->>'q','')||'%';
begin
 select * into strict who from person where uid=u;
 if op in ('storeRead','storeSave') then return storefront(u,b);end if;
 if exists(select 1 from merchant where uid=u) and op not in
  ('read','menu','reviews','categories','search','dishSave','dishDelete','rooms') then
  raise exception '商家只能维护本店资料及菜品';end if;
 if op in ('menu','reviews','meal','star','dishSave','dishDelete') and not exists(select 1 from shop where id=i and listed is true)
 then raise exception '门店不在当前清单';end if;
 if op='create' and exists(select 1 from jsonb_array_elements_text(b->'ids') x where not exists(select 1 from shop where id=x::int and listed is true))
 then raise exception '请选择清单内门店';end if;
 if op in ('dishSave','dishDelete','overview','queue','moderate') then return manage(u,b);
 elsif op='menu' then
  return jsonb_build_object('items',array(select jsonb_build_object('pos',pos,'name',name,'origin',origin,'price',unit_price,'unit',unit,'photo',photo,'revision',revision) from dish where shop_id=i order by pos));
 elsif op='categories' then return (select jsonb_agg(jsonb_build_object('name',name) order by name) from category c where exists(select 1 from shop where listed is true and kind=c.name));
 elsif op='report' then
  d1:=coalesce(nullif(b->>'from','')::date,date '1900-01-01'); d2:=coalesce(nullif(b->>'to','')::date,current_date);
  if d1>d2 then raise exception '日期区间有误';end if;
  return report_for(u,d1,d2);
 elsif op='reviews' then
  return jsonb_build_object('items',array(select jsonb_build_object('taste',taste,'value',value_score,'service',service,'note',body) from meal join review on meal_id=meal.id where state='approved' and shop_id=i order by posted desc));
 elsif op in ('publish','withdraw') then
  perform 1 from meal where uid=u and id=i for update;
  if not found then raise exception '只能操作自己的评价';end if;
  if op='publish' then
   if coalesce(length(trim(b->>'body')),0) not between 1 and 240 then raise exception '短评须为 1 至 240 个字';end if;
   delete from review where meal_id=i;
   insert into review(meal_id,body) values(i,trim(b->>'body'));
  else delete from review where meal_id=i;end if;
 elsif op='save' or op='remove' then
  if not who.manager then raise exception '只允许管理员操作';end if;
  if op='save' then
   if coalesce(length(trim(b->>'name')),0)=0 or coalesce(length(trim(b->>'kind')),0)=0 then raise exception '店名和分类不能为空';end if;
   if exists(select 1 from shop where name=trim(b->>'name') and id is distinct from i) then raise exception '该店名已存在';end if;
   if (b->>'price')::numeric<=0 then raise exception '人均价格须为正数';end if;
   if coalesce(length(trim(b->>'area')),0)=0 then raise exception '商圈不能为空';end if;
   insert into category values(trim(b->>'kind')) on conflict do nothing;
  end if;
  if op='remove' then
   if exists(select 1 from shop where id=i and src is not null) then raise exception '原始门店不可删除';end if;
   if exists(select 1 from dish where shop_id=i) then raise exception '请先移除该店菜品';end if;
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
  if (select count(distinct t::int) from jsonb_array_elements_text(b->'ids') t)<>jsonb_array_length(b->'ids') then raise exception '候选店不能重复';end if;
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
   if nullif(b->>'budget','')::numeric<=0 then raise exception '预算必须大于零';end if;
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
  return jsonb_build_object('ids',array(select id from shop where listed is true and (not coalesce((b->>'recent')::boolean,false) or not exists(select 1 from meal where uid=u and shop_id=shop.id and day>=current_date-6)) and (name ilike q or exists(select 1 from dish where shop_id=shop.id and name ilike q)) and (coalesce(length(trim(b->>'kind')),0)=0 or kind=b->>'kind') and ((b->>'lo') is null or price>=(b->>'lo')::numeric) and ((b->>'hi') is null or price<=(b->>'hi')::numeric)));
 elsif op='read' then
  return jsonb_build_object('history', (select jsonb_object_agg(id::text,name) from shop where listed is false and (id in (select shop_id from meal where uid=u) or id in (select shop_id from candidate join member using(code) where uid=u))), 'me',to_jsonb(who)||jsonb_build_object('store',(select shop_id from merchant where uid=u)),'shops',(select jsonb_agg(to_jsonb(s)||jsonb_build_object('cover',(select cover from merchant where shop_id=s.id),'dishes',array(select name from dish where shop_id=s.id order by pos),'origin',(select origin from dish where shop_id=s.id limit 1),'score',t.score,'samples',t.samples,'fav',exists(select 1 from star where uid=u and shop_id=s.id)) order by s.id) from shop s left join summary t on t.shop_id=s.id where s.listed is true),
  'meals',array(select to_jsonb(m)||jsonb_build_object('published',(select body from review where meal_id=m.id),'reviewState',(select state from review where meal_id=m.id),'reason',(select reason from review where meal_id=m.id)) from meal m where uid=u order by day desc,id desc),
  'rooms',jiashi.room_list(u));
 elsif op='rooms' then return jsonb_build_object('rooms',jiashi.room_list(u));
 else raise exception '未知操作';end if;
 return jsonb_build_object('code',k,'id',i);
end $$;
commit;
