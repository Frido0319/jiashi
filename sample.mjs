// Optional samples for a stopped local demo. Never connect to the formal service.
import {connect,action} from './database.mjs'
import {fileURLToPath} from 'node:url'
const db=await connect(process.env.JIASHI_DATA||fileURLToPath(new URL('./.data',import.meta.url)))
try {
 await db.transaction(async tx=>{
  for(const [user,ids] of [['demo_li',[2,5,1,7]],['demo_zhang',[4,3,8]]]){
   const run=(op,data={})=>action(tx,user,{op,...data})
   const x=await run('read')
   if(x.me.store||x.meals.length||x.shops.some(s=>s.fav)){
    console.log(user,'保留现有数据');continue
   }
   for(const id of ids.slice(0,-1))await run('star',{id})
   for(const [j,id] of ids.entries()){
    const d=new Date()
    d.setDate(d.getDate()-[1,3,6,10][j])
    const day=d.toLocaleDateString('sv-SE')
    await run('meal',{id,day,paid:[0,12,76.5,58,59,42,0,18,60][id],
      taste:[5,4,4,5][j],service:4,value_score:[4,5,4,4][j],
      note:'课堂演示 · '+['同学聚餐','晚课前用餐','午餐','周末简餐'][j]})
   }
   const y=await run('read')
   if(y.meals.length!==ids.length||y.shops.filter(s=>s.fav).length!==ids.length-1)throw Error('样例核对失败')
   console.log(user,'用餐',ids.length,'收藏',ids.length-1)
  }
 })
}finally{await db.close()}
