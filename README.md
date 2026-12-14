# JobsDeviceInfo

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、前端架构](#frontend-architecture)
- [二、后端架构](#backend-architecture)
- [三、部署与本地预览](#deployment)
  - [3.1、Cloudflare Workers](#cloudflare-worker)
  - [3.2、Cloudflare Pages](#cloudflare-pages)
  - [3.3、MacOS 本地预览](#macos-preview)
- [四、技术栈与版本](#versions)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

- JobsDeviceInfo 是面向本人和已明确同意的设备使用者的设备信息采集站。在电脑打开 [设备采集站](https://jobs-device-info-pages.pages.dev/) 生成二维码，手机扫码确认后，结果同步到电脑。
- iPhone 与 iPad 可通过系统描述文件回传可用的 UDID、IMEI 等字段，也可选择浏览器采集。Android 与鸿蒙（含鸿蒙 3）通过浏览器提交公开信息。页面区分系统回传、浏览器信息和手工补录，并按字段说明缺失原因。
- 会话有效期为 15 分钟，结果限发起配对的电脑与认领会话的手机查看。采集结果用于设备信息核对。签名、字段和权限边界见[服务端说明](./src/README.md)。
- [GitHub](https://github.com/JobsKits/JobsDeviceInfo) · [Gitee](https://gitee.com/JobsGo/JobsDeviceInfo)

## 一、<span id="frontend-architecture">前端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

电脑浏览器创建配对会话并生成二维码。手机扫码认领同一会话，选择系统或浏览器采集。页面根据会话状态更新字段、来源和缺失说明，支持复制、补录和清除。[页面实现](./public/README.md)

```mermaid
flowchart LR
    Computer["电脑浏览器"] --> Pair["创建配对并生成二维码"]
    Pair --> Phone["手机扫码认领"]
    Phone --> Collect{"采集方式"}
    Collect --> Apple["iPhone / iPad 系统确认"]
    Collect --> Browser["浏览器确认并提交"]
    Apple --> Result["会话收到结果"]
    Browser --> Result
    Result --> Display["手机查看、电脑同步"]
```

## 二、<span id="backend-architecture">后端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[Cloudflare Pages](https://developers.cloudflare.com/pages/) 通过 `DEVICE_SERVICE` 内部绑定把网页和 API 请求交给同一 [Worker](https://developers.cloudflare.com/workers/)。Worker 验证配对凭据、会话 Cookie、用户同意和适用的系统回传，使用 [D1](https://developers.cloudflare.com/d1/) 保存短期记录，每 15 分钟清理过期数据。[API 与存储](./src/README.md)

```mermaid
flowchart LR
    Entry["Cloudflare Pages 公网入口"] -->|DEVICE_SERVICE| Worker["JobsDeviceInfo Worker"]
    Worker --> Assets["静态网页资源"]
    Worker --> Session["配对、采集与结果接口"]
    Profile["iPhone / iPad 系统回传"] --> Entry
    Session --> DB[("Cloudflare D1")]
    Cron["每 15 分钟清理过期记录"] --> DB
```

## 三、<span id="deployment">部署与本地预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

### 3.1、<span id="cloudflare-worker">Cloudflare Workers</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

核对[部署设置](./deploy.settings.json)中的 Cloudflare 账户、Worker 名称、D1 名称及可选独立域名。双击 [Worker 发布入口](<./【MacOS】🚀部署到Cloudflare.command>)，确认后复用已授权的 Wrangler，应用 D1 迁移并发布业务和网页资源。对应页面可用 ← 返回，接管既有同名资源须输入全大写 `YES`。[Worker 配置](./wrangler.json)

```mermaid
flowchart LR
    Settings["核对账户与资源名"] --> Ready["确认依赖与 Wrangler 授权"]
    Ready --> Migrate["应用 D1 迁移"]
    Migrate --> Deploy["发布 Worker 和静态资源"]
    Deploy --> Verify["验证 HTTPS 与 API 健康"]
```

### 3.2、<span id="cloudflare-pages">Cloudflare Pages</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

业务或网页有更新时先发布 Worker。双击 [Pages 发布入口](<./【MacOS】🌐部署Pages入口.command>)，核对当前账户、已存在的 Pages 项目和 `DEVICE_SERVICE` 绑定。接管确认页可用 ← 返回，首次接管须输入全大写 `YES`。健康检查通过后更新公开入口、部署收据及本地快捷方式。[Pages 配对设置](./pages/README.md)

```mermaid
flowchart LR
    Existing["核对已上线 Worker 与 Pages 项目"] --> Build["构建 Pages 转发入口"]
    Build --> Publish["部署并绑定现有 Worker"]
    Publish --> Health["验证 Pages 生产域及 API"]
    Health --> Shortcut["更新访问入口和快捷方式"]
```

### 3.3、<span id="macos-preview">MacOS 本地预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双击 [本地预览入口](<./【MacOS】🧪本地预览.command>)，确认后构建二维码资源，初始化本地 D1 并启动 `127.0.0.1:8787`。按 Ctrl+C 停止。手机真机采集使用[公开 HTTPS 入口](https://jobs-device-info-pages.pages.dev/)重新生成二维码。[本机联调](./scripts/README.md)

```mermaid
flowchart LR
    Run["确认本地预览"] --> Assets["构建二维码资源"]
    Assets --> LocalDB["迁移本地 D1"]
    LocalDB --> Serve["启动 127.0.0.1:8787"]
    Serve --> Check["打开页面并验证本机接口"]
```

<span id="cloudflare-release-rollback">恢复已知发布版本</span>时，分别核对 Worker 活动版本或 Pages 生产部署，并验证公开地址与 API。涉及数据库迁移时另行核对 D1 恢复点。[Workers 回滚](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/) · [Pages 回滚](https://developers.cloudflare.com/pages/configuration/rollbacks/)

## 四、<span id="versions">技术栈与版本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 层级 | 实际技术与版本 |
| --- | --- |
| 项目 | `1.0.0` |
| Web | HTML、CSS、原生 JavaScript，`qrcode 1.5.4` |
| 服务端 | Cloudflare Workers、Pages 和 D1，Worker 与 Pages 的兼容日期为 `2026-10-28` |
| 系统回传 | `asn1js 4.0.0`、`pkijs 4.0.1`、`fast-xml-parser 5.11.2` |
| 构建与发布 | Node.js `≥22.13.0`、`esbuild 0.28.2`、`wrangler 4.154.0` |
| 测试 | Node.js 测试运行器、`jsqr 1.4.0` |

[依赖清单](./package.json) · [依赖锁](./package-lock.json) · [测试源码](./tests/)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
