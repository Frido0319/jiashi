# 嘉食记 · 同济嘉定美食与多人选餐

[![双系统验证](https://github.com/Frido0319/jiashi/actions/workflows/test.yml/badge.svg)](https://github.com/Frido0319/jiashi/actions/workflows/test.yml)

从嘉定校区附近的餐厅中选出 2 至 8 家，用房间码邀请同伴。大家分别滑动卡片表达意愿，提交自己的预算。房主在全员提交后公布结果。系统保留结算时的价格快照，也会解释超预算、被排除和需要重新协商的候选。

|版本|运行条件|用途|
|---|---|---|
|本地体验版|Node.js 24，Windows 或 Ubuntu|同一套 Vue 业务组件、SQL 和初始数据。使用内嵌 PostgreSQL（PGlite）、本地身份切换和原生分类选择器|
|课程正式版|KingbaseES V9、KES Plus、对应授权与项目模板|平台登录、应用权限、自定义 REST 接口、k-picker。详见[正式版说明](platform/README.md)|

## 从零启动体验版

先安装 [Node.js 24](https://nodejs.org/)，下载并解压仓库，或使用 Git 克隆。第一次启动需要联网下载 npm 依赖。不要直接双击 index.html。

**Windows** 在解压目录双击 `start.cmd`。也可在 PowerShell 进入项目目录后执行 `.\start.cmd`。

**Ubuntu** 在项目目录执行 `bash start.sh`。

两个系统也可以直接在终端运行以下命令。Windows 若限制 PowerShell 脚本，用 npm.cmd 替代 npm。

```sh
git clone https://github.com/Frido0319/jiashi.git
cd jiashi
npm ci
npm start
```

终端出现网址后打开 [本机嘉食记](http://127.0.0.1:7826/)。保持终端开启，Ctrl+C 停止。已安装依赖时可直接执行 npm start。端口冲突时，在 PowerShell 先执行 `$env:PORT="7828"`，在 Ubuntu 执行 `PORT=7828 npm start`。

## 体验与验证

1. 首页可查店名或菜名，例如“赣味辣子鸡”。初始库有 215 家候选店、573 条菜名、73 个分类。部分门店只有搜索推荐，价格未核实则为空。数据来自 2026 年 12 月的课程调研，不代表实时营业状态或销量。
2. 打开两个独立浏览器窗口，分别选小张、小郭。从一个窗口选两家店并建房，另一个输入房间码加入。房主开始后分别投票，再公布结果。两个窗口需连接同一个本机服务。
3. 在足迹页记一笔消费并提交短评。切换管理员后审核，通过后查看公开评分。回到学生身份查看个人食报。初始库没有虚构的消费和选餐历史。
4. 数据保存在项目内的 `.data/`。停服后备份并移走整个目录，下次启动会恢复初始数据。不要让多个服务同时打开同一数据目录。体验版可自由选择管理员，只限本机试用，不要对外开放。
5. 页面在无图片时显示文字。原调研截图缺少公开传播授权，未包含在仓库中。拥有内部图片资料的使用者可将匹配 media.json 的原始编号 PNG 放入 `private-media/` 后重启。该清单依赖原页面截图的裁切位置。自己的菜品照片可直接在管理页上传。

```sh
npm run build
npm test
node smoke.mjs
```

测试会使用独立的内存库和临时目录。覆盖建库、权限、投票、价格快照、审核、统计、补采数据、HTTP 双人选餐和重启持久化。测试期间请空出 17826 端口。仓库 Actions 验证体验版，未安装商业平台。

## 项目结构

- src/components 下为找店、管理、多人选餐的 Vue 实现。src/views/jiashi 下为正式版六个路由。
- sql 下为数据库对象、候选数据、平台适配与回归脚本。不能按文件名依次全执行。
- database.mjs 和 server.mjs 实现本机体验。platform 下为正式版接入工具。
- 使用独立浏览器登录和正式授权时，按[平台接入说明](platform/README.md)操作。请勿上传数据库目录、授权文件、登录状态或应用配置。
