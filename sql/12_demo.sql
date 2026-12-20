begin;
set search_path=jiashi,pg_catalog;
insert into person(uid,label,manager) values('demo_owner','店主',false);
insert into merchant(uid,shop_id) values('demo_owner',2);
commit;
