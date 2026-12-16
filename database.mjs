import { PGlite } from '@electric-sql/pglite'
import { readFileSync } from 'node:fs'

export const sql = file => readFileSync(new URL('./sql/' + file + '.sql', import.meta.url), 'utf8')
export async function connect(directory) {
  const db = new PGlite(directory)
  await db.exec("SET TIME ZONE 'Asia/Shanghai'")
  const ready = (await db.query("SELECT to_regclass('jiashi.shop') AS table_name")).rows[0].table_name
  if (!ready) {
    const files = ['01','02','03','05','06','08','10_dp']
    const batch = files.map(file => sql(file).trim().replace(/^begin;/i,'').replace(/commit;$/i,'')).join('\n')
    await db.exec('BEGIN;\n' + batch + '\nCOMMIT;')
  }
  await db.exec('SET search_path=jiashi,pg_catalog')
  return db
}
export async function action(db, actor, payload) {
  if (!['demo_zhang','demo_li','admin'].includes(actor)) throw Error('演示身份无效')
  const result = await db.query('SELECT jiashi.act($1::text,$2::jsonb) AS result',[actor,JSON.stringify(payload)])
  return result.rows[0].result
}
