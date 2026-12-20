import { mkdtempSync,rmSync } from 'node:fs'
import { join } from 'node:path'
import { tmpdir } from 'node:os'
import { PGlite } from '@electric-sql/pglite'
import assert from 'node:assert/strict'
import {connect,sql,action} from './database.mjs'

const folder=mkdtempSync(join(tmpdir(),'jiashi-upgrade-'))
let db
try{
  db=new PGlite(folder)
  for(const name of ['01','02','03','05','06','08','10_dp'])await db.exec(sql(name))
  await action(db,'demo_li',{op:'star',id:62})
  await action(db,'demo_li',{op:'meal',id:62,day:'2025-01-01',paid:18,taste:5,service:4,value_score:5})
  await db.close()
  db=await connect(folder)
  const data=await action(db,'demo_li',{op:'read'})
  assert.equal(data.shops.length,10)
  assert.ok(data.history['62'])
  assert.equal((await db.query('select count(*)::int n from jiashi.shop')).rows[0].n,215)
  assert.equal((await db.query('select count(*)::int n from jiashi.star')).rows[0].n,1)
  assert.equal((await action(db,'admin',{op:'overview'})).dishes,30)
  assert.equal((await action(db,'demo_li',{op:'categories'})).length,9)
  assert.equal((await action(db,'demo_li',{op:'search',q:'赣味辣子鸡'})).ids.length,0)
  await assert.rejects(action(db,'demo_li',{op:'create',ids:[1,62]}),/请选择清单/)
  console.log('Upgrade PASS: 215 preserved, 10 listed, personal history retained')
}finally{
  if(db && !db.closed)await db.close()
  rmSync(folder,{recursive:true,force:true})
}
