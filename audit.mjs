import {connect,action} from './database.mjs'

const db=await connect()
const host='demo_zhang',guest='demo_li',owner='demo_owner'
let n=0
function ok(label,condition){
 console.log(++n,condition?'PASS':'FAIL',label)
 if(!condition)process.exitCode=1
}
const run=(user,op,p={})=>action(db,user,{op,...p})
async function reject(label,user,op,p,pattern){
 try{await run(user,op,p)}catch(e){ok(label,pattern.test(e.message));if(!pattern.test(e.message))console.error(e.message);return}
 ok(label,false)
}
try{
 for(const ids of [[1],[1,1],[1,2,3,4,5,6,7,8,9]])await reject('候选数量或重复 '+ids,host,'create',{ids},/2 至 8|重复/)
 for(const budget of [0,-1,1.234,1000000])await reject('建房预算 '+budget,host,'create',{ids:[1,2],budget},/预算/)
 ok('无失败残留',(await run(host,'rooms')).rooms.length===0)
 const {code}=await run(host,'create',{ids:[1,2],budget:60})
 const vote={code,choices:{1:3,2:2}}
 await reject('独自开局',host,'start',{code},/至少两位/)
 await reject('提前投票',host,'vote',vote,/等待/)
 await run(guest,'join',{code})
 await run(guest,'join',{code})
 ok('重复加入不增加人数',(await db.query('select count(*)::int n from jiashi.member where code=$1',[code])).rows[0].n===2)
 for(const op of ['start','cancel'])await reject('访客 '+op,guest,op,{code},/房主/)
 await run(host,'start',{code})
 await reject('中途加入','demo_apply','join',{code},/已开始/)
 await reject('非成员投票','demo_apply','vote',vote,/加入/)
 for(const choices of [{1:2},{1:2,2:4},{1:2,3:2}])await reject('非法意愿 '+JSON.stringify(choices),guest,'vote',{code,choices},/意愿/)
 await run(host,'vote',{...vote,budget:60})
 await reject('提前结算',host,'finish',{code},/投票|提交|完成/)
 await reject('投票预算精度',guest,'vote',{...vote,budget:12.345},/预算/)
 await run(guest,'vote',{...vote,budget:40})
 await run(guest,'vote',{...vote,budget:35})
 ok('改票未重复计票',(await db.query('select count(*)::int n from jiashi.vote where code=$1',[code])).rows[0].n===4)
 await reject('访客结算',guest,'finish',{code},/房主/)
 await run(host,'finish',{code})
 await reject('结算后改票',guest,'vote',vote,/结束/)
 const [item]= (await run(owner,'menu',{id:2})).items
 const dish={id:2,pos:item.pos,name:item.name,revision:item.revision,unit:'份',price:39}
 await reject('跨店编辑',owner,'dishSave',{...dish,id:1},/只允许|商家只能/)
 await reject('第四道推荐菜',owner,'dishSave',{...dish,pos:4},/三道/)
 await reject('无单位',owner,'dishSave',{...dish,unit:''},/单位/)
 await reject('负标价',owner,'dishSave',{...dish,price:-9},/单价/)
 await run(owner,'dishSave',dish)
 await reject('过期修改',owner,'dishSave',dish,/变更/)
 const updated=(await run(owner,'menu',{id:2})).items.find(x=>x.pos===dish.pos)
 ok('商家改价后来源更新',updated.origin==='门店维护')
 await reject('学生看管理统计',host,'overview',{},/管理员/)
 await reject('商家给自己打分',owner,'meal',{id:2},/商家只能/)
}finally{await db.close()}
