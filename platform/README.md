# KingbaseES 与 KES Plus 正式版接入

原环境为 KingbaseES V009R002C016 和 KES Plus 3.1.6，前端模板使用 @kesplus/template-vite 3.1.7-rc.1。平台安装介质、专用 npm 包、模板、应用元数据和授权由使用者从课程或厂商取得。Windows 和 Ubuntu 需分别安装适用的运行环境。此仓库只提供项目业务层及适配工具。

## 1　初始化独立的业务库

先建好 KES Plus 应用并确认其业务库。用有权限的账号连接该库，在空的 jiashi 模式环境下按下列顺序用 ksql 的 -f 选项执行 UTF-8 文件。每次启用 -v ON_ERROR_STOP=1。不要在现有业务库重复建表。

```text
01.sql → 02_ten.sql → 03.sql → 05.sql → 06.sql → 08.sql → 11_merchant.sql → 14_admission.sql → 16_room_budget.sql → 18_menu.sql → 19_price_rules.sql → 20_demo_prices.sql → 22_live.sql → 23_matches.sql
```

旧版 215 店库先停写，使用 sys_dump 备份 jiashi 模式并确认可恢复。已更新至 V1.7.1 的库依次执行 11_merchant.sql、14_admission.sql 和 16_room_budget.sql。v1.8 从 14 开始，v2.0 RC1 和 RC2 仅执行一次 16_room_budget.sql，详见[迁移与验收](ADMISSION.md)。已有历史门店仍在库内，原始 11–215 号点评店默认隐藏。旧库升级前请先结束已有选餐房间。新库不要导入旧版 02.sql 或 10_dp.sql。业务表检查应有 10 家可见、30 个推荐菜位、9 个可见分类。

已有 16 号脚本的正式库先停写、备份并执行 [18_menu.sql](../sql/18_menu.sql)。脚本按原门店链接和旧值补充营业时间，仅给初始版本且无价格和单位的推荐菜填价。可重复运行。先在事务中用 ROLLBACK 替换末尾 COMMIT 演练，原始十店库应更新 11 道菜和 8 家店。已维护过的数据可能命中更少。提交后需回退时，在恢复库核对备份，只还原此次修改且此后未再编辑的记录。

16_room_budget.sql 复用 member.budget，在建房事务内保存房主预算。迁移前停止写入，检查 room_budget(text) 不存在并试恢复备份。单独回退此迁移时可在事务中恢复 14_admission.sql 的 act 函数定义（用 CREATE OR REPLACE），再删除 room_budget(text)，保留已保存的预算。17_room_test.sql 在带初始十店数据的隔离库验证预算、结算和解绑重申，最后回滚。

07_regression 和 09_access 分别在独立连接回滚验证。12_demo 创建模拟店主，仅用于隔离体验；13_store_test 和 15_admission_test 只在带 12_demo 的全新测试库运行。正式平台的商家绑定和 Windows 主机配置见[局域网指南](LAN.md)。若需回退到旧版本，停写并备份升级后数据，在隔离空库恢复升级前备份，验证旧版程序后再切换连接，禁止直接重放旧初始化脚本。体验版回退应使用停服时保存的 .data 副本和对应版本代码。

正式接口从当前数据库角色按冒号拆分的第三段获取 uid。需在平台配置对应用户，并确保 jiashi.person 中的 uid 与实际角色匹配。种子身份 demo_zhang、demo_li 和 admin 只表示业务映射，不会创建平台账号。仅将授权管理员标记为 manager。

## 2　平台 REST 接口

在应用的 system 模块创建启用认证、禁止匿名的 POST 接口 `/jiashi/action`，入参 payload 为 VARCHAR，返回 JSON 对象，使用参数绑定。

```sql
SELECT jiashi.api(#{payload}) AS result
```

给学生与管理员角色分配接口权限。业务管理操作会在数据库中再次校验用户。原项目使用 labshare、labStudent、appAdmin。04.sql 是该旧应用的元数据适配参考，依赖 labshare_whoami 等模板记录。全新应用请在平台界面配置，勿直接执行 04.sql。核对平台角色解析结果及访问控制。正式环境应限制业务库连接并复核 PUBLIC 的函数执行权限。

## 3　合并前端

在 KES Plus 官方生成的兼容项目上操作，先备份。在本仓库根目录执行以下命令，路径替换为本人的项目文件。路径含空格时请加引号。

```sh
node platform/overlay.mjs "path/to/your-app.ksp"
```

脚本只从本机配置提取应用标识和代码，在 platform/overlay/src 生成可合并源码。将 components、services 和 views/jiashi 合入模板 src，合并 app.jsx 的路由配置和 global.scss，保留平台所需的其他功能。使用模板自带锁文件及配套依赖执行 pnpm build。不要用体验版 vite.config.js 覆盖平台模板。前端使用认证头及平台生成的本地登录信息，业务入口为 /jiashi/explore。

## 4　本地启动

先启动数据库与平台服务。Python 3.10+ 下在仓库根目录执行下列命令。平台地址默认 http://127.0.0.1:8088，可用 KES_URL 指定自己的本机地址。JIASHI_DIST 必须指向正式构建的 dist。

Windows PowerShell

```powershell
py -m pip install -r platform/requirements.txt
$env:JIASHI_DIST="C:\projects\your-app\dist"
py platform/serve_kes.py
```

Ubuntu

```sh
python3 -m pip install -r platform/requirements.txt
JIASHI_DIST=/path/to/your-app/dist python3 platform/serve_kes.py
```

打开 http://127.0.0.1:7827/jiashi/explore，用平台分配的账号登录，检查类别、管理权限及投票。若登录后查不到用户，核实角色当前值、业务库与 person 表。代理仅供本机开发。没有该平台环境时使用仓库根目录的跨平台体验版。


### 从 18 号版本升级

暂停写入，备份 jiashi 模式并确认可恢复。按顺序执行 19_price_rules.sql 和 20_demo_prices.sql。前者沿用 16 号的 act 入口，增加投票预算检查和价格来源触发器。后者只为原始十店中未编辑的无价推荐菜写入 19 条演示估价。真实营业环境跳过 20 号。用 21_price_test.sql 在课程十店库复测，测试带回滚。不要重放建库脚本。

回退时在停写状态下还原升级前备份。若升级后已有业务写入，先在独立库恢复备份，只还原未被再次编辑的估价行、旧 act 函数及触发器状态，核对后再切换。体验版回退需同时还原旧代码及数据目录备份。

### 同步选餐升级

先停止业务写入并备份 jiashi，确认可恢复。在已完成 19 号规则升级的正式库执行一次 22_live.sql，21 号仅为回滚测试。同步部署 Food.vue 和 LiveRound.vue，保留 RoomDeck.vue 展示旧房间。新房间的 ballot 从 0 开始，旧房间为 NULL。检查两名学生首轮出现同一家店，一人换店不能提前推进，下一轮全票后刷新仍显示同一结果。回退请使用升级前库和前端备份，保留升级后的新增业务记录另行核对。

### 商家全票选中场次

仅统计新版已结束且全员同意本店的房间，每间计一次。正式库完成 22 号迁移后先备份，再执行 sql/23_matches.sql 并同步 StorePortal.vue。回退时用 22 号脚本末尾的 act 函数定义恢复（保留 jiashi 搜索路径），勿重放建表操作。体验版重启自动升级。
