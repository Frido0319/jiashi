// Create a separate overlay for an existing KES Plus project. Never edit it in place.
import { readFileSync, writeFileSync, cpSync, existsSync } from 'node:fs'
import { resolve,dirname,join } from 'node:path'
import { fileURLToPath } from 'node:url'
const root=dirname(dirname(fileURLToPath(import.meta.url)))
if(!process.argv[2])throw Error('Provide the path to your generated .ksp project file')
const project=JSON.parse(readFileSync(resolve(process.argv[2]),'utf8').replace(/^\uFEFF/,''))
const {appCode,appInfo}=project
if (![appCode,appInfo?.id].every(x=>typeof x==='string' && /^[a-zA-Z0-9_-]+$/.test(x)))throw Error('Invalid appCode or appInfo.id')
const dest=join(root,'platform','overlay','src')
if(existsSync(dest))throw Error('Move the previous platform/overlay directory first')
cpSync(join(root,'src'),dest,{recursive:true})
const service=join(dest,'services','food.js')
writeFileSync(service,readFileSync(service,'utf8').replace('__JIASHI_APP_ID__',appInfo.id).replace('__JIASHI_APP_CODE__',appCode))
console.log('Generated platform/overlay/src. Merge with your KES Plus template.')
