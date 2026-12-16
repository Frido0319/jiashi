import { spawn } from 'node:child_process'
import { once } from 'node:events'
import { setTimeout as wait } from 'node:timers/promises'
import { mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import assert from 'node:assert/strict'
const dir=mkdtempSync(join(tmpdir(),'jiashi-测试 '))
const url='http://127.0.0.1:17826'
async function check(reload) {
  const child=spawn(process.execPath,['server.mjs'],{env:{...process.env,PORT:'17826',JIASHI_SMOKE:'1',JIASHI_DATA:dir},stdio:['pipe','inherit','inherit']})
  const done=once(child,'exit')
  try {
    let ready=false
    for(let i=0;i<120 && child.exitCode===null;i++){
      await wait(250)
      try{ready=(await (await fetch(url)).text()).includes('嘉食记')}catch{}
      if(ready)break
    }
    assert.ok(ready && child.exitCode===null)
    async function call(actor,b){
      const res=await fetch(url+'/action',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({actor,b})})
      assert.equal(res.status,200)
      return res.json()
    }
    const a='demo_zhang',b='demo_li'
    if(!reload) {
      await call(a,{op:'star',id:1})
      const {code}=await call(a,{op:'create',ids:[1,2]})
      await call(b,{op:'join',code})
      await call(a,{op:'start',code})
      for(const actor of [a,b])await call(actor,{op:'vote',code,budget:100,choices:{1:3,2:0}})
      await call(a,{op:'finish',code})
    }
    const data=await call(a,{op:'read'})
    assert.equal(data.shops.find(x=>x.id===1).fav,true)
    assert.equal(data.rooms[0].phase,'done')
    assert.equal(data.rooms[0].outcome.find(x=>x.id===1).grade,'ok')
    console.log(reload?'Restart PASS':'HTTP vote PASS')
  }finally{child.stdin.end();await done}
}
try{await check(false);await check(true)}finally{rmSync(dir,{recursive:true,force:true})}
