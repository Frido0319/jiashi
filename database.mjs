import { PGlite } from '@electric-sql/pglite'
import { readFileSync } from 'node:fs'

export const sql = file => readFileSync(new URL('./sql/' + file + '.sql', import.meta.url), 'utf8')
export async function connect(directory) {
  const db = new PGlite(directory)
  await db.exec("SET TIME ZONE 'Asia/Shanghai'")
  const ready = (await db.query("SELECT to_regclass('jiashi.shop') AS table_name")).rows[0].table_name
  if (!ready) {
    const files = ['01','02_ten','03','05','06','08','11_merchant','12_demo']
    const batch = files.map(file => sql(file).trim().replace(/^begin;/i,'').replace(/commit;$/i,'')).join('\n')
    await db.exec('BEGIN;\n' + batch + '\nCOMMIT;')
  }
  if (ready && !(await db.query("SELECT to_regclass('jiashi.merchant') AS m")).rows[0].m) {
    const batch=['11_merchant','12_demo'].map(x=>sql(x).trim().slice(6,-7)).join('\n')
    await db.exec('BEGIN;'+batch+'COMMIT;')
  }
  if (!(await db.query("SELECT to_regclass('jiashi.merchant_application') AS m")).rows[0].m) await db.exec(sql("14_admission"))
  if (!(await db.query("SELECT to_regprocedure('jiashi.room_budget(text)') AS f")).rows[0].f) await db.exec(sql("16_room_budget"))
  await db.exec(sql("18_menu"))
  if (!(await db.query("SELECT to_regprocedure('jiashi.dish_price_source()') AS f")).rows[0].f) await db.exec(sql("19_price_rules"))
  await db.exec(sql("20_demo_prices"))
  if (!(await db.query("SELECT to_regprocedure('jiashi.live_action(text,jsonb)') AS f")).rows[0].f) await db.exec(sql("22_live"))
  if (!(await db.query("SELECT 1 FROM pg_proc WHERE oid=to_regprocedure('jiashi.act(text,jsonb)') AND prosrc like '%''matches''%'")).rows.length) await db.exec(sql("23_matches"))
  await db.exec('SET search_path=jiashi,pg_catalog')
  await db.exec("insert into jiashi.person values('demo_apply','入驻体验',false) on conflict do nothing")
  return db
}
export async function action(db, actor, payload) {
  if (!['demo_zhang','demo_li','admin','demo_owner','demo_apply'].includes(actor)) throw Error('演示身份无效')
  const result = await db.query('SELECT jiashi.act($1::text,$2::jsonb) AS result',[actor,JSON.stringify(payload)])
  return result.rows[0].result
}
