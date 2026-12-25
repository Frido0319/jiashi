import {connect,action} from './database.mjs'
import assert from 'node:assert/strict'
const db=await connect()
const h='demo_zhang',g='demo_li'
let code
const run=(a,op,p={})=>action(db,a,{code,op,...p})
const room=async a=>(await run(a,'rooms')).rooms.find(r=>r.code===code)
const cast=(a,r,yes)=>run(a,'ballot',{id:r.current,turn:r.turn,yes})
try{
 for(const u of ['admin','demo_owner']) await assert.rejects(run(u,'create'),/学生/)
 await run(h,'create',{ids:[1,2]}) // A pending legacy room must not displace a new result.
 code=(await run(h,'create')).code
 assert.equal((await room(h)).total,0)
 await assert.rejects(run(h,'start'),/等待/)
 await run(g,'join',{code:code.toLowerCase()})
 await assert.rejects(run(g,'start'),/房主/)
 await run(h,'start')
 await assert.rejects(run('demo_apply','join'),/已经/)
 await assert.rejects(run(h,'finish'),/房主/)
 const seen=new Set()
 let old
 for(let i=1;i<=10;i++){
  const r=await room(h)
  assert.equal(r.current,(await room(g)).current)
  assert.equal(r.position,i)
  assert(!seen.has(r.current));seen.add(r.current)
  if(old)await assert.rejects(cast(h,old,true),/切换/)
  await assert.rejects(cast('demo_apply',r,true),/未加入/)
  await cast(h,r,false)
  await assert.rejects(cast(h,r,true),/已投票/)
  const other=await room(g)
  assert.equal(other.submitted,1)
  assert.equal(other.current,r.current)
  assert(!other.voted && !('approvals' in other) && !('choices' in other))
  assert(other.members.every(m=>Object.keys(m).join()==='name'))
  await cast(g,r,true)
  old=r
 }
 assert.deepEqual((await room(g)).outcome,[])
 await run(h,'again');await run(h,'start')
 const r=await room(h)
 assert(r.turn>old.turn)
 await db.query("update jiashi.merchant set shop_id=$1 where uid='demo_owner'",[r.current])
 const matches=async()=> (await run('demo_owner','storeRead',{id:r.current})).matches
 assert.equal(await matches(),0)
 await Promise.all([cast(h,r,true),cast(g,r,true)])
 assert.equal(await matches(),1)
 assert.equal((await room(g)).outcome[0].id,r.current)
 assert.equal((await room(h)).phase,'done')
 assert.equal((await run(h,'rooms')).rooms[0].code,code)
 assert.equal((await room(h)).outcome[0].grade,'ok')
 await assert.rejects(cast(g,r,false),/已结束/)
 assert.equal((await db.query('select count(*)::int n from jiashi.vote where code=$1',[code])).rows[0].n,0)
 console.log('Live PASS: 10 unique, anonymous, retry, unanimous')
}finally{await db.close()}
