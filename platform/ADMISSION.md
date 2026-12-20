# v2.0 门店入驻与审核设计

KES Plus 负责平台账号及业务接口权限。管理员核对数据库角色后将业务 uid 写入 person。新申请人使用 manager=false 的独立普通账号，避免占用用于聚餐的学生账号。前端不接受客户端指定的申请人或审批人。业务入口 api 从登录角色解析 uid，act 读取身份后分派请求。个人记录保留在数据库，转为店主后停止学生业务。尚在组队或投票时须先结束房间。

## 表与约束

```mermaid
erDiagram
  person ||--o{ merchant_application : submits
  person o|--o{ merchant_application : reviews
  merchant_application ||--|{ audit_log : records
  merchant_application o|--o| merchant : authorizes
  person ||--o| merchant : operates
  shop ||--o| merchant : assigned
  shop o|--o{ merchant_application : targets
  shop ||--o{ meal : visited
  meal ||--o| review : rated
  review ||--o| review_reply : answered
  person ||--o{ review_reply : writes
```

- merchant_application 存申请、待变更门店原始快照、拟变更字段、联系方式、审核理由与时间。认领、新店和变更共用状态机。结构化 JSONB 仅保存审批当时的资料，查询和统计使用 shop 的业务字段。队列及个人历史有独立索引。部分唯一索引限制每个账号仅一条待审记录。
- merchant 的主键 uid 和唯一外键 shop_id 保证一人一店、一店一主。历史绑定没有申请编号和时间，迁移时保留空值。封面迁移到 shop。新店在审核通过时才生成 ID，已有店铺保持原 ID。
- audit_log 通过行触发器记录提交和状态转换。撤回由申请人执行，审批由另一名管理员执行，驳回必须说明原因。再次提交创建新记录。申请人只能读取自己的申请，演示时请使用模拟资料。图片经浏览器压缩为 JPEG，数据库限制格式与大小，后台需人工核实真实性。
- review_reply 和 review 通过 meal_id 一对一关联。商家仅回复本店公开短评，回复经管理员通过后公开。修改回复重新送审。管理员提交时检查短评版本和回复修订号。学生撤回短评时一并删除回复。

## 单次审批

1. decide_store 锁定待审记录并检查登录身份。通过时锁定申请人的 person 行。认领和变更还会锁定目标门店，并核对店名、商圈、分类和地址快照。
2. 认领写入归属，新店先创建门店再绑定，资料变更只更新已核对的本店。绑定唯一性冲突会终止该次请求。冲突方保留待审记录，管理员可给出明确驳回理由。
3. 更新状态和审核时间，触发日志写入。全部变更在同一数据库事务完成，异常时一起回滚。

## 升级、回退和验收

1. 先停写。正式库核对 shop、merchant 和 person，并确认 merchant_application 不存在。用 sys_dump 备份 jiashi 模式，先在空库试恢复。体验版停服后备份 .data。保留旧前端构建。
2. 已运行 v1.8 的正式库仅执行一次 [14_admission.sql](../sql/14_admission.sql)，再部署对应前端。旧版 act 改名为内部 act_v1，仅供复用旧操作。read、reviews、storeRead 及新操作从新 act 入口执行，禁止直接向业务账号开放内部函数或表写权限。体验版启动时自动迁移。
3. 对比迁移前后的门店数、已绑定账号、菜品及历史记录。核对旧店照片。回退先停写，另存升级后产生的数据，在隔离库恢复旧备份并切回旧版前端和连接。体验版配套恢复旧 .data 与代码。
4. 空白隔离测试库按正式版顺序建表并加入 12_demo 演示店主，分别运行回滚测试 07、09、13、15。npm test 补测越权、冲突、空地址老店、重复审批。双连接验证可用两个普通账号认领同一家店，再用两名管理员同时通过。预期一条成功、一条待审、一条绑定和三条状态日志。
5. 正式端验收需独立的平台申请人和管理员账号。验证提交、驳回重提、通过、刷新后进入本店、跨店操作被拒，以及学生可见的资料和回复。体验版自由切换身份仅用于本机演示。
