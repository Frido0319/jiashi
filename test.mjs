import { connect, sql, action } from './database.mjs'
import assert from 'node:assert/strict'
try {
  const db=await connect()
  for (const file of ['07_regression','09_access']) {
    await db.exec(sql(file))
    console.log(file, 'PASS')
  }
  const read=await action(db,'demo_zhang',{op:'read'})
  assert.equal(read.shops.length,215)
  assert.equal(read.shops.flatMap(s=>s.dishes).length,573)
  assert.equal((await action(db,'admin',{op:'categories'})).length,73)
  assert.equal((await action(db,'admin',{op:'overview'})).dishes,573)
  assert.ok((await action(db,'demo_li',{op:'search',q:'赣味辣子鸡'})).ids.includes(62))
  await db.close()
  console.log('215 shops / 573 dishes / 73 categories PASS')
} catch(e) {console.error(e.message,e.detail,e.where,e.position,e.query?.slice(+e.position-90,+e.position+80));process.exitCode=1}
