import http from 'node:http'
import { readFileSync, existsSync } from 'node:fs'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { connect,action } from './database.mjs'

const root=fileURLToPath(new URL('.',import.meta.url))
const port=Number(process.env.PORT||7826)
const media=join(root,'private-media')
const photo=id=>join(media,String(id).padStart(3,'0')+'.png')
const covers=JSON.parse(readFileSync(join(root,'media.json'),'utf8'))
for(const id of Object.keys(covers)) if(!existsSync(photo(id))) delete covers[id]
const db=await connect(process.env.JIASHI_DATA || join(root,'.data'))
const hosts=['127.0.0.1','localhost'].map(x=>x+':'+port)
const server=http.createServer(async(req,res)=>{
  function send(status,data,type='application/json; charset=utf-8'){
    res.writeHead(status,{'Content-Type':type,'X-Content-Type-Options':'nosniff','Cache-Control':'no-store'})
    res.end(Buffer.isBuffer(data)?data:JSON.stringify(data))
  }
  try{
    if(!hosts.includes(req.headers.host)) return send(403,{})
    const path=req.url.split('?')[0]
    if(req.method==='POST' && path==='/action'){
      if((req.headers.origin && req.headers.origin!=='http://'+req.headers.host) || !req.headers['content-type']?.startsWith('application/json'))return send(403,{})
      let data=''
      req.setEncoding('utf8')
      for await(const chunk of req){data+=chunk;if(data.length>110000)return send(413,{msg:'请求过大'})}
      const {actor,b}=JSON.parse(data)
      return send(200,await action(db,actor,b))
    }
    if(req.method!=='GET')return send(405,{})
    if(path==='/local-covers')return send(200,covers)
    const id=path.match(/^\/local-cover\/(\d+)$/)?.[1]
    if(id && covers[id])return send(200,readFileSync(photo(id)),'image/png')
    if(path==='/')return send(200,readFileSync(join(root,'dist','index.html')),'text/html; charset=utf-8')
    const asset=path.match(/^\/assets\/([\w.-]+\.(js|css))$/)
    if(asset)return send(200,readFileSync(join(root,'dist','assets',asset[1])),asset[2]==='js'?'text/javascript':'text/css')
    send(404,{})
  }catch(e){send(400,{msg:e.code==='P0001'?e.message:'请检查输入或关联记录'})}
})
server.listen(port,'127.0.0.1',()=>console.log('嘉食记  http://127.0.0.1:'+port))
for(const signal of ['SIGINT','SIGTERM'])process.on(signal,()=>server.close(async()=>{await db.close();process.exit()}))
if(process.env.JIASHI_SMOKE==='1'){
  process.stdin.resume()
  process.stdin.on('end',()=>server.close(async()=>{await db.close();process.exit()}))
}
