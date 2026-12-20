# 在同一个局域网使用嘉食记

适用场景为短时间课堂联调。一台 Windows 或 Ubuntu 主机运行 KingbaseES、KES Plus 和 HTTPS 入口。其他设备只开浏览器，访问同一个入口。数据库和平台后端只需本机监听。禁止把身份可自由切换的 7826 体验服务开放给其他设备。

## 一次性准备

1. 主机按[正式版接入说明](README.md)构建正式版。确认 dist 下同时存在 index.html 和 server.json。启动本机 KingbaseES 和 KES Plus，后者默认监听 127.0.0.1:8088。不要把数据库端口、平台后台端口或 7826 暴露到局域网。
2. 在平台创建两名不同的学生账号和一个独立商家账号，均使用正常登录和验证码。为三个账号授予嘉食记业务接口权限，商家不要授予管理员权限。平台账号和业务身份需同时存在。每个用户第一次接入前检查其实际数据库角色，按冒号拆分后的第三段为业务 uid，不要照抄显示昵称。
3. 在业务库按下面示例建立映射。把三个占位 uid 换成已核实的身份。已有 person 行时先核实身份和权限并省略对应插入。示例让店主管理 2 号店。一店一主，不允许客户端自选店铺或自行提升权限。若此前已为该店绑定演示身份，先由维护者核实后把 merchant.uid 更新到真实商家，保留原店铺照片。

```sql
BEGIN;
INSERT INTO jiashi.person(uid,label,manager) VALUES
 ('student_uid_1','学生甲',false),
 ('student_uid_2','学生乙',false),
 ('merchant_uid','店主',false);
INSERT INTO jiashi.merchant(uid,shop_id) VALUES ('merchant_uid',2);
COMMIT;
```

4. 先在主机 7827 完成各账号登录、查店、商家保存信息和两人建房测试。再开 HTTPS 共享。未配置有效平台账户时，运行 SQL 不能替代登录注册。
5. 使用可信的专用网络，例如允许设备互访的个人热点。主机运行 ipconfig 或 ip addr，查找私有 IPv4。客户端在 Wi-Fi 详情找自己的 IPv4。两台设备地址不同。不要填写公网地址、网关、127.0.0.1 或 0.0.0.0。

## Windows 主机

安装 Python 3.12，双击 platform/start-lan.cmd。依次输入正式前端 dist 的完整路径、主机 IP、另一个设备的 IP。首次运行需要联网安装依赖。也可在仓库根目录使用 PowerShell，示例地址均需替换。

```powershell
py -3.12 -m venv platform/.venv
platform\.venv\Scripts\python.exe -m pip install -r platform/requirements.txt
platform\.venv\Scripts\python.exe platform/lan.py --dist "D:\course\app\dist" --bind 192.168.1.20 --client 192.168.1.21
```

如有多个客户端，为每个设备再加一个 --client 参数。主机自己也可以使用该 HTTPS 网址。若防火墙拦截，只在专用网络允许指定客户端到主机 TCP 8443，演示后移除临时规则。脚本不修改系统防火墙。

## Ubuntu 主机

```sh
python3 -m venv platform/.venv
platform/.venv/bin/python -m pip install -r platform/requirements.txt
platform/.venv/bin/python platform/lan.py --dist /path/to/app/dist --bind 192.168.1.20 --client 192.168.1.21
```

## 登录与验收

- 默认不共享。显式启动 lan.py 后仅绑定指定的私有 IPv4。客户端访问终端打印的地址，如 https://192.168.1.20:8443/jiashi/explore 。不要在客户端输入 localhost。
- 每次启动在临时目录生成一张有效期 12 小时的自签证书。首次访问浏览器会提示不信任。通过主机屏幕核对证书 SHA-256 指纹和 IP，无法核对、指纹不符或设备无法信任该证书时停止登录，不要关闭浏览器安全功能。使用专门的课程测试账号。重启后需重新核对。
- 甲建房，乙用房间码加入。两人分别提交不同意愿，甲结算，乙刷新核对结果。切换商家维护自家资料，学生刷新查看。提交一条短评，管理员通过后店主点「刷新评分」。店主不应看到私人备注和消费金额。
- 若验证码不显示，先检查本机 8088 与 appCode。若只在其他设备超时，检查设备 IP、网络隔离和防火墙。403 时检查地址白名单、浏览器同源请求和平台接口路径。网关只开放项目所需的登录、菜单和业务接口。其他版本平台可能需要按实际路径适配。
- 演示结束退出账户并按 Ctrl+C 停止网关。终端持续运行才可访问。此方案未提供公网托管、自动证书信任或生产级运维。
