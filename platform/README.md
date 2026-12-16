# KingbaseES 与 KES Plus 正式版接入

原环境为 KingbaseES V009R002C016 和 KES Plus 3.1.6，前端模板使用 @kesplus/template-vite 3.1.7-rc.1。平台安装介质、专用 npm 包、模板、应用元数据和授权由使用者从课程或厂商取得。Windows 和 Ubuntu 需分别安装适用的运行环境。此仓库只提供项目业务层及适配工具。

## 1　初始化独立的业务库

先建好 KES Plus 应用并确认其业务库。用有权限的账号连接该库，在空的 jiashi 模式环境下按下列顺序用 ksql 的 -f 选项执行 UTF-8 文件。每次启用 -v ON_ERROR_STOP=1。不要在现有业务库重复建表。

```text
01.sql → 02.sql → 03.sql → 05.sql → 06.sql → 08.sql → 10_dp.sql
```

已建好 V1.7 且缺少补采的环境只需备份后执行 10_dp.sql。07_regression.sql 和 09_access.sql 分别用新的连接运行，均为回滚测试。确认门店 215、菜品 573、分类 73。正式接口从当前数据库角色按冒号拆分的第三段获取 uid。需在平台配置对应用户，并确保 jiashi.person 中的 uid 与实际角色匹配。种子身份 demo_zhang、demo_li 和 admin 只表示业务映射，不会创建平台账号。仅将授权管理员标记为 manager。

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
