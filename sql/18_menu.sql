begin;
-- 2026-12-20 大众点评各分店菜单照片。按普通单点价记录，拍摄日期未知。
-- 仅匹配初始门店与原始菜品，不回填商家改动过的记录。
update jiashi.dish d
set unit_price=v.price, unit=v.unit, revision=d.revision+1,
    name=case when v.dish='辣鸡爪1' then '辣鸡爪' else v.dish end,
    origin=case when s.id=2 then '点评历史菜单 · 2023-12' else '点评菜单参考价 · 2026-12 查阅' end
from jiashi.shop s, (values
 -- https://www.dianping.com/photos/4495204077/type 牛羊双拼及精品肥牛中份，取非会员价。
 (2,'G2zcBykmPrnoTgW5','牛羊肉双拼',49,'份'),
 (2,'G2zcBykmPrnoTgW5','精品肥牛（中份）',52,'份'),
 (4,'lad8sIgUot2FNpQK','小炒黄牛肉',69,'份'),
 (4,'lad8sIgUot2FNpQK','刀板香老豆腐',32,'份'),
 (7,'H4jCwS7yVEUH8OzZ','香辣兰花干',4,'份'),
 (7,'H4jCwS7yVEUH8OzZ','虎皮鸡脚',5,'份'),
 (7,'H4jCwS7yVEUH8OzZ','爆汁臭豆腐',6,'份'),
 (8,'k3Y5pjLjHvoKwUpZ','一级五花肉',38,'斤'),
 (10,'l3D9jEukOZhCHXdn','安格斯肥牛部队锅',98,'份'),
 (10,'l3D9jEukOZhCHXdn','蒜香韩式炸鸡',48,'份'),
 (10,'l3D9jEukOZhCHXdn','辣鸡爪1',36,'份')
) v(id,slug,dish,price,unit)
where s.id=v.id and s.src='https://www.dianping.com/shop/'||v.slug
  and d.shop_id=s.id and d.name=v.dish and d.origin='详情推荐'
  and d.revision=1 and d.unit_price is null and d.unit is null;

update jiashi.shop s set hours=v.new_hours
from (values
 (3,'h1pjtuCLHu8BonSQ','10:00开始营业','10:00–22:00'),
 (4,'lad8sIgUot2FNpQK','09:30开始营业','09:30–14:00、16:30–21:00'),
 (5,'G35NENWd8DH9Q8yK','11:00开始营业','11:00–21:00'),
 (6,'l4qObgwPFJtURvj0','营业至02:00','10:00–次日02:00'),
 (7,'H4jCwS7yVEUH8OzZ','11:00开始营业','11:00–22:00'),
 (8,'k3Y5pjLjHvoKwUpZ','10:30开始营业','10:30–次日00:30'),
 (9,'k6jibiwPrtFlIE7c','10:00开始营业','10:00–23:00'),
 (10,'l3D9jEukOZhCHXdn','10:00开始营业','10:00–21:00')
) v(id,slug,old_hours,new_hours)
where s.id=v.id and s.src='https://www.dianping.com/shop/'||v.slug and s.hours=v.old_hours;
commit;
