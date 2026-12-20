# 嘉食记 · 同济嘉定美食与多人选餐

[![Windows 与 Ubuntu 体验版测试](https://github.com/Frido0319/jiashi/actions/workflows/test.yml/badge.svg)](https://github.com/Frido0319/jiashi/actions/workflows/test.yml)

**从同济大学嘉定校区附近的餐厅里，选一家大家都愿意去、预算也合适的店。** 房主选出 2 至 8 家候选店，同伴通过房间码加入。每个人独立投票，系统根据意愿和预算解释匹配结果。

[快速启动](#快速启动) · [双人选餐](#双人选餐) · [局域网共享](platform/LAN.md) · [数据库设计](#数据库设计) · [正式平台接入](platform/README.md) · [Git 版本管理](#git-版本管理)

## 选择运行方式

| | 本地体验版 | KES Plus 课程正式版 |
|---|---|---|
| 适用场景 | Windows 或 Ubuntu 上快速体验、开发和测试 | 课程演示、平台授权与数据库验收 |
| 数据库 | PGlite，内嵌 PostgreSQL | KingbaseES V9 |
| 身份与分类选择 | 浏览器切换演示身份，原生选择器 | KES Plus 登录与角色授权，k-picker |
| 本机入口 | [体验版首页](http://127.0.0.1:7826/) | [正式版找店](http://127.0.0.1:7827/jiashi/explore) |
| 准备工作 | 安装 Node.js 24 | 自备兼容平台、授权和应用模板，按[接入说明](platform/README.md)配置 |

两个版本共用 Vue 业务组件、核心 SQL 和初始数据。GitHub Actions 在 Windows 和 Ubuntu 验证体验版。正式版另需平台服务、角色映射和应用配置，未在 Windows 上完成整套平台验收。

## 快速启动

安装 [Node.js 24](https://nodejs.org/)，首次安装依赖需要联网。以下两种方式任选一种。

**只想试用**　[下载 main 分支 ZIP](https://github.com/Frido0319/jiashi/archive/refs/heads/main.zip)，完整解压后进入含有 `package.json` 的文件夹。

| 系统 | 启动方式 |
|---|---|
| Windows | 双击 `start.cmd`，或在 PowerShell 执行 `.\start.cmd` |
| Ubuntu | 打开终端，执行 `bash start.sh` |

**准备参与开发**　安装 [Git](https://git-scm.com/downloads)，打开终端执行以下命令。ZIP 解压目录不带 Git 历史。

```sh
git clone https://github.com/Frido0319/jiashi.git
cd jiashi
npm ci
npm start
```

终端出现网址后打开 **http://127.0.0.1:7826/**。保持终端开启，按 Ctrl+C 停止。依赖没有变化时，下次在项目目录运行 `npm start` 即可。体验版允许自由切换管理员，仅供本机使用。

## v2.0 候选版 · 商家入驻

1. 右上角切到「演示 · 入驻体验」，打开「我的 → 商家入驻」。认领未绑定门店或填写新店资料并上传自有照片。请使用模拟联系人和手机号。
2. 切换管理员，打开「入驻审核」。可填写原因驳回，回到申请人修改并重提。审核通过将立即绑定门店。
3. 切回入驻体验账号，刷新后进入专属商家中心。该账号不再参与学生选餐。可直接修改价格、营业时间与封面，店名、地址、分类和商圈变更需再次审核。顾客评价中可回复已公开的短评。管理员在「评价审核」发布回复。
4. 初始展示 10 家店。认领保持店铺总数不变，新店通过后会增加一家。已通过的认领会持久保存。首次升级前先停服备份 .data。详见[数据库设计与迁移](platform/ADMISSION.md)。

## 商家与局域网

体验版右上角选「演示 · 商家」，默认绑定第 2 家呼伦小筑。修改资料并保存后，切换学生身份查看。店主可查看本店综合、口味、性价比和服务评分。只有经过管理员审核的短评参与计算。没有样本时显示横线。

跨设备选餐请使用[正式版局域网指南](platform/LAN.md)。一台主机运行正式服务，客户端浏览器访问其 HTTPS 地址。默认不开共享。

## 双人选餐

1. 打开普通窗口和无痕窗口，访问同一个本机地址。分别选「小张」和「小郭」。
2. 小张在「发现美食」加入至少两家餐厅，前往「一起吃」创建房间。小郭输入房间码加入。
3. 房主开始投票。两人分别滑动卡片或用按钮选择意愿，填写预算并提交。公布前可以更新自己的投票。
4. 两人都提交后，由房主结束并公布。对照两个窗口的结果，再刷新检查结果是否保留。

**可以试试**　两人对第一家都选「想吃」，预算均高于该店参考人均。第二家由一人选「排除」。公布后比较两家的结果。若门店缺少参考人均，系统在有预算限制时会标记价格未知。

| 页面 | 可体验的操作 |
|---|---|
| 发现美食 | 搜索「一篮呼伦贝尔羊肉」，再试分类、人均范围和近七天未吃筛选 |
| 一起吃 | 建房、加入、滑动投票、改票、公布结果 |
| 我的 · 收藏 | 收藏门店，再到收藏页确认或移除 |
| 我的 · 用餐与评价 | 记录实付、评分和私人备注，另写公开短评 |
| 我的 · 个人食报 | 按消费日期查询个人支出和分类趋势 |
| 我的门店 | 店主申请变更店名和地址，修改营业时间、人均和照片，维护三道推荐菜，查看公开评分及短评 |
| 管理 | 维护门店及推荐菜，审核短评，查看选餐成功率 |

初始库没有预填消费和投票历史。想看公开评分变化，可先用学生身份提交短评，再切换管理员审核，最后回到学生身份撤回短评。

## 数据库设计

业务模式 `jiashi` 包含 13 张表。完整建表语句和升级脚本见 [sql](sql/)。

| 业务 | 表 | 关键关系 |
|---|---|---|
| 用户与餐厅 | `person`、`category`、`shop`、`dish` | 门店关联分类，每店最多三个推荐菜位 |
| 门店归属 | `merchant` | 一位店主绑定一家店，入驻审批通过后绑定 |
| 收藏和评价 | `star`、`meal`、`review` | 每条用餐记录最多关联一条当前短评，审核通过后计入公开评分 |
| 多人选餐 | `room`、`member`、`candidate`、`vote` | 两条复合外键确保投票者和候选门店属于同一房间 |
| 价格历史 | `price_log` | 触发器记录门店参考人均的变化，菜品单价和个人实付单独存储 |

一次结算从 [RoomDeck.vue](src/components/RoomDeck.vue) 发起。数据库 [act](sql/14_admission.sql) 分派到选餐函数，后者 锁定房间并检查身份，[finish 和 ranking](sql/05.sql) 检查投票完成情况、计算匹配结果并保存快照。后续修改门店人均不会改写已公布的结果。

体验版首次启动由 [database.mjs](database.mjs) 在事务内执行 `01 → 02_ten → 03 → 05 → 06 → 08 → 11_merchant → 12_demo → 14_admission`。**不要把所有 SQL 按文件名顺序执行。** `04` 依赖特定平台元数据，`07` 和 `09` 是回滚测试。已有 V1.7.1 体验库首次启动自动执行 11 和 12，请先停服备份 .data。13_store_test 为独立测试。

### 数据与图片

- 初始快照包含 **10 家候选店、30 条菜名、9 个分类**。旧库升级保留原 215 家，只展示原清单前 10 家和自行新增的门店。数据来自 2026 年 12 月的课程调研。推荐顺序不代表销量，营业提示可能只包含开门或打烊时间。未核实的菜品单价留空。
- 原始调研截图未取得公开传播授权，公开仓库默认显示文字。若已有配套内部资源，将编号 PNG 放在仓库根目录的 `private-media/` 下，例如 `private-media/001.png`，重启服务。裁切位置由 [media.json](media.json) 指定。自有菜品照片可从管理页上传。
- 体验版数据默认保存在 `.data/`。需要重新体验初始数据时，先停服并备份，将该目录移出仓库，再启动。不要让多个服务同时打开同一个数据目录。

## Git 版本管理

建议两人共用一个稳定的 `main` 分支，每项改动单独开分支。下面以改进门店筛选为例。开始前先检查工作区，已有未提交改动时先保存。

### 1. 同步主分支并新建分支

```sh
git status
git switch main
git pull --ff-only origin main
git switch -c feat/shop-filter
```

### 2. 修改后检查、测试并提交

```sh
git diff
npm run build
npm test
node smoke.mjs
git add src/components/Food.vue
git diff --cached
git commit -m "改进门店筛选条件的重置逻辑"
git push -u origin feat/shop-filter
```

按实际修改替换文件名和提交说明。后续在同一分支继续提交时，直接 `git push`。在 GitHub 上[创建 Pull Request](https://github.com/Frido0319/jiashi/compare)，目标选 `main`，请组员检查，并确认两项系统测试通过后再合并。没有写权限的贡献者可以从自己的 Fork 发起请求。

### 3. 给稳定版本打标签

示例假设下一版已完成、合并、测试通过，且版本号已与 `package.json` 一致。发布时用实际版本号替换示例中的 `v1.9.0`。标签标记一个确定的提交，方便答辩时找回同一份源码。

```sh
git switch main
git pull --ff-only origin main
git log -1 --oneline
git tag -a v1.9.0 -m "数据库完整性改进"
git push origin v1.9.0
```

### 4. 查历史、查看旧版或撤销提交

```sh
git log --oneline --graph --decorate -12
git tag --list
git show --stat HEAD
```

- **单独查看旧版**　已存在上述标签时，执行 `git worktree add --detach ../jiashi-v1.9.0 v1.9.0`。在新目录运行 `npm ci` 和 `npm start`。先停止旧服务或另选端口。
- **取消暂存，保留文件修改**　执行 `git restore --staged README.md`。
- **撤销已共享的普通提交**　从更新后的 main 新建修复分支，执行 `git revert 提交哈希`，将“提交哈希”换成实际值。测试后按上面的流程提交合并请求。不要强推覆盖组员历史。

**Git 恢复的是源码。** 数据库记录、授权和私有图片需要独立备份。涉及 SQL 的版本应同时记录升级与回滚办法。公开提交前查看 `git diff --cached`，不要加入密码、登录状态、应用配置或调研截图。

## 测试与常见问题

[双系统测试](.github/workflows/test.yml) 在每次推送后执行依赖安装、构建、数据库回归和 HTTP 流程测试。可在 [Actions](https://github.com/Frido0319/jiashi/actions) 查看各步骤日志。

| 情况 | 处理方式 |
|---|---|
| PowerShell 禁止执行 npm.ps1 | 使用 `npm.cmd ci` 和 `npm.cmd start`，或双击启动脚本 |
| 7826 已被占用 | PowerShell 先执行 `$env:PORT="7828"` 再运行 `npm.cmd start`。Ubuntu 执行 `PORT=7828 npm start` |
| 测试连接失败 | 先构建前端，确保测试端口 17826 空闲。[smoke.mjs](smoke.mjs) 使用临时目录验证双人投票与重启后的收藏和结果 |
| 切换版本后依赖不匹配 | 停服后在目标目录执行 `npm ci`，再检查该版本数据库迁移说明 |
| 需要平台账号、正式权限或 k-picker | 使用[正式平台接入说明](platform/README.md)，体验版无需平台账号 |
