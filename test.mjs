import { connect, sql, action } from './database.mjs'
import assert from 'node:assert/strict'
try {
  const db=await connect()
  await db.exec(sql("18_menu"))
  await db.exec(sql('20_demo_prices'))
  assert.equal((await db.query("select count(*)::int n from jiashi.dish where origin like '演示估价%'")).rows[0].n,19)
  assert.equal((await action(db,"admin",{op:"overview"})).priced,30)
  assert.equal((await db.query("select unit from jiashi.dish where shop_id=8 and unit_price=38")).rows[0].unit,"斤")
  for (const file of ['07_regression','09_access','13_store_test','15_admission_test','17_room_test','21_price_test']) {
    await db.exec(sql(file))
    console.log(file, 'PASS')
  }
  for (const budget of [0,-1,0.001,1000000,'NaN']) await assert.rejects(action(db,'demo_zhang',{op:'create',ids:[1,2],budget}),/人均预算/)
  assert.equal((await action(db,'demo_zhang',{op:'rooms'})).rooms.length,0)
  const read=await action(db,'demo_zhang',{op:'read'})
  assert.equal(read.shops.length,10)
  assert.equal(read.shops.flatMap(s=>s.dishes).length,30)
  assert.equal((await action(db,'admin',{op:'categories'})).length,9)
  assert.equal((await action(db,'admin',{op:'overview'})).dishes,30)
  assert.ok((await action(db,'demo_li',{op:'search',q:'一篮呼伦贝尔羊肉'})).ids.includes(2))
  for(const [user,op,id] of [["demo_owner","storeSave",1],["demo_li","storeRead",2],["demo_owner","dishDelete",1],["demo_owner","moderate",2],["demo_owner","meal",2],["demo_owner","overview",2]]){
    await assert.rejects(action(db,user,{op,id,pos:1,revision:1}),/只允许|商家只能/)
  }
  const request={op:'apply',mode:'claim',target:1,contact:'演示',phone:'13000000000',note:'认领测试'}
  const apply=(who,b={})=>action(db,who,{...request,...b})
  const decide=(who,id,state='approved')=>action(db,who,{op:'decide',id,state})
  await assert.rejects(apply('admin'),/管理员/)
  await assert.rejects(apply('demo_li',{target:2}),/不可认领/)
  await assert.rejects(apply('demo_li',{phone:'123'}),/手机号/)
  const missing=read.shops.find(s=>s.addr==null)
  if(missing){
    await apply('demo_zhang',{target:missing.id}).then(x=>decide('admin',x.id))
    await action(db,'demo_zhang',{op:'storeSave',id:missing.id,name:missing.name,addr:null,hours:'10:00-22:00',price:35})
    await assert.rejects(action(db,'demo_zhang',{op:'storeSave',id:missing.id,name:missing.name,addr:'新地址',hours:'10:00-22:00'}),/变更申请/)
  }
  const first=await apply('demo_apply')
  const second=await apply('demo_li')
  await assert.rejects(apply('demo_li'),/待审核/)
  await assert.rejects(decide('demo_li',first.id),/管理员/)
  await assert.rejects(decide('demo_li',first.id,'cancelled'),/撤回/)
  await assert.rejects(decide('admin',first.id,'rejected'),/驳回原因/)
  await decide('admin',first.id)
  await assert.rejects(decide('admin',first.id),/已处理/)
  await assert.rejects(decide('admin',second.id),/已绑定/)
  await assert.rejects(action(db,'demo_apply',{op:'star',id:1}),/商家只能/)
  assert.equal((await action(db,'demo_li',{op:'applications'})).items[0].state,'pending')
  assert.equal((await db.query('select count(*)::int n from jiashi.audit_log where application_id in ($1,$2)',[first.id,second.id])).rows[0].n,3)
  console.log('Admission isolation, stale decisions, duplicate claims PASS')
  await db.close()
  console.log('10 shops / 30 dishes / 9 categories PASS')
} catch(e) {console.error(e.message,e.detail,e.where,e.position,e.query?.slice(+e.position-90,+e.position+80));process.exitCode=1}
