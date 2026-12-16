begin;
set search_path=jiashi,pg_catalog;
alter table meal alter column note drop not null;
alter table shop add constraint shop_valid_text check (length(trim(name))>0 and trim(name) is not null and trim(kind) is not null and trim(area) is not null);
create table category(name varchar(50) primary key check(name=trim(name) and name<>''));
insert into category select distinct kind from shop;
alter table shop add foreign key(kind) references category(name);
create table review(meal_id int primary key references meal on delete cascade,body varchar(240) not null check(trim(body) is not null and length(trim(body))>0),posted timestamptz not null default now());
create or replace view summary as select shop_id,count(*) samples,round(avg((taste+value_score+service)/3.0),1) score,null::numeric actual from meal join review on meal_id=meal.id group by shop_id;
alter table room add phase text not null default 'legacy' check(phase in ('legacy','ready','voting','done','cancelled'));
alter table member add budget numeric(8,2) check(budget>0);
alter table vote add choice int check(choice between 0 and 3);
alter table room add outcome jsonb;
create index member_person on member(uid,code);
create function ranking(k text) returns jsonb language sql stable set search_path=jiashi,pg_catalog as $$
with totals as (
 select s.id,s.name,s.price,count(*) filter(where choice=3) as yeses,
 count(*) filter(where choice=1) as reluctant,bool_or(choice=0) blocked,
 (select min(budget) from member where code=k) cap
 from vote v join shop s on s.id=v.shop_id where v.code=k group by s.id,s.name,s.price
), ranked as (
 select id,name,price,yeses,reluctant,case when blocked then 'excluded'
 when cap is not null and price is null then 'unknown'
 when price>cap then 'over'
 when reluctant>0 then 'retry' else 'ok' end grade from totals
)
select jsonb_agg(to_jsonb(ranked) order by reluctant,yeses desc,id) from ranked
$$;
create or replace procedure finish(k text) language plpgsql as $$
begin
 if (select count(*) from member where code=k)<2 or exists(select 1 from member m join candidate c using(code) where m.code=k and not exists(select 1 from vote v where v.code=k and v.uid=m.uid and v.shop_id=c.shop_id)) then raise exception '至少需要两人，且所有成员都要完成投票';end if;
 update room set done=true,outcome=ranking(k),phase='done' where code=k and phase='voting';
 if not found then raise exception '尚未开始或已结束';end if;
end $$;
create function report_for(u text,d1 date,d2 date) returns jsonb language sql stable set search_path=jiashi,pg_catalog as $$
with a as (select shop_id,paid,day,kind,name from meal join shop on shop.id=meal.shop_id where uid=u and day between d1 and d2)
select jsonb_build_object('total',coalesce(sum(paid),0),'n',count(*),'avg',round(avg(paid),2),'stores',count(distinct shop_id),
 'topShop',(select name from a group by name order by count(*) desc,name limit 1),
 'bars',array(select jsonb_build_array(kind,count(*)) from a group by kind order by count(*) desc,kind),
 'trend',array(select jsonb_build_array(to_char(day,'YYYY-MM'),sum(paid)) from a group by to_char(day,'YYYY-MM') order by to_char(day,'YYYY-MM'))) from a
$$;
revoke all on function ranking(text),report_for(text,date,date) from public;
commit;
