begin;
-- 仅课程演示。价格是模拟数据，不能用作门店实际报价。
update jiashi.dish d
set unit_price=v.price, unit=v.unit, revision=d.revision+1,
    origin='演示估价 · 非门店报价'
from jiashi.shop s, (values
 (1,'H5X2UjPuR7gBD5QM','红烧肉',6,'份'),
 (1,'H5X2UjPuR7gBD5QM','大排',5,'份'),
 (1,'H5X2UjPuR7gBD5QM','鸡腿',5,'只'),
 (2,'G2zcBykmPrnoTgW5','一篮呼伦贝尔羊肉',58,'中份'),
 (3,'h1pjtuCLHu8BonSQ','呷哺特供肥牛',32,'份'),
 (3,'h1pjtuCLHu8BonSQ','自制蘸料',6,'位'),
 (3,'h1pjtuCLHu8BonSQ','超浓郁番茄锅',12,'锅'),
 (4,'lad8sIgUot2FNpQK','黄焖鱼杂王',88,'份'),
 (5,'G35NENWd8DH9Q8yK','铜炉鸡锅',78,'锅'),
 (5,'G35NENWd8DH9Q8yK','美味裙带菜',8,'份'),
 (5,'G35NENWd8DH9Q8yK','大虾鸡锅',98,'锅'),
 (6,'l4qObgwPFJtURvj0','冷锅鸭血',12,'份'),
 (6,'l4qObgwPFJtURvj0','石磨黑豆花',12,'份'),
 (6,'l4qObgwPFJtURvj0','手切吊龙',38,'份'),
 (8,'k3Y5pjLjHvoKwUpZ','地锅贴饼',10,'份'),
 (8,'k3Y5pjLjHvoKwUpZ','活杀土鸡',38,'斤'),
 (9,'k6jibiwPrtFlIE7c','烤鱼拼牛蛙',108,'锅'),
 (9,'k6jibiwPrtFlIE7c','鸡拼烤鱼',98,'锅'),
 (9,'k6jibiwPrtFlIE7c','饮料小吃自助',6,'位')
) v(id,slug,dish,price,unit)
where s.id=v.id and s.src='https://www.dianping.com/shop/'||v.slug
 and d.shop_id=s.id and d.name=v.dish and d.origin='详情推荐'
 and d.revision=1 and d.unit_price is null and d.unit is null;
commit;
