# <img src="./icon.png" width="40" height="40" alt=""> JobsDeviceInfo

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb) ![Type Device Info](https://img.shields.io/badge/type-Device%20Info-475569)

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

JobsDeviceInfo 让本人或已明确同意的设备使用者在电脑打开[设备采集站](https://jobs-device-info-pages.pages.dev/)生成二维码，手机扫码确认后，两端即可核对同一份设备信息。

- [**iPhone**](https://www.apple.com/iphone/) 与 [**iPad**](https://www.apple.com/ipad/) 可通过系统描述文件回传可用的 UDID、IMEI 等字段，也可选择浏览器采集。
- [**Android**](https://developer.android.com/) 与[**鸿蒙**](https://developer.huawei.com/consumer/cn/harmonyos/)（含鸿蒙 3）通过浏览器提交公开信息。页面区分系统回传、浏览器信息和手工补录，并按字段说明缺失原因。
- [**Three.js**](https://threejs.org/) 绘制可拖动的手机，屏幕随会话状态变化。无法显示三维画面时保留静态示意图，扫码、复制和补录仍可操作。
- 会话有效期为 15 分钟。配对结果限发起配对的电脑与认领会话的手机查看，用于设备信息核对。签名、字段和权限边界见[服务端说明](./代码/项目代码/后端/Worker/README.md)。

[产品代码](./代码/项目代码/README.md) · [部署入口](./部署/README.md) · [需求](./需求/README.md) · [测试](./测试/README.md) · [资产与验证范围](./项目相关报告/资产盘点/README.md) · [**GitHub**](https://github.com/JobsKits/JobsDeviceInfo) · [**Gitee**](https://gitee.com/JobsGo/JobsDeviceInfo)

## 一、<span id="frontend-architecture">前端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

电脑和手机共用[一张网页](./代码/项目代码/前端/Web/JavaScript/README.md)。配对码只保存在页面内存。页面通过同源接口获取结果，硬件编号不写入浏览器本地存储。连接中断时展示明确标记的本地演示，恢复后用真实结果替换。

```mermaid
flowchart TD
    Computer["电脑创建配对"] --> Pair["本地生成二维码"]
    Pair --> Phone["手机扫码并同意认领"]
    Phone --> Collect{"选择采集方式"}
    Collect --> Apple["苹果系统确认"]
    Collect --> Browser["浏览器提交"]
    Apple --> API["同源会话 API"]
    Browser --> API
    API --> View["app.js 轮询并更新页面"]
    View --> Result["两端复制、补录或清除"]
    View --> Scene["三维手机或静态示意图"]
```

## 二、<span id="backend-architecture">后端架构</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**Cloudflare Pages**](https://developers.cloudflare.com/pages/) 通过 `DEVICE_SERVICE` 内部绑定把网页和 API 请求交给同一 [**Worker**](https://developers.cloudflare.com/workers/)。Worker 验证配对凭据、会话 Cookie、用户同意和适用的系统回传，使用 [**D1**](https://developers.cloudflare.com/d1/) 保存短期记录，每 15 分钟清理过期数据。[API 与存储](./代码/项目代码/后端/Worker/README.md)

```mermaid
flowchart TD
    Entry["Pages · worker.js"] -->|DEVICE_SERVICE| Worker["Worker · index.js"]
    Worker --> Assets["静态资源 .web-build"]
    Worker --> Session["配对、采集与结果接口"]
    Profile["iPhone / iPad 系统回传"] --> Entry
    Session --> DB[("Cloudflare D1")]
    Cron["每 15 分钟清理过期记录"] --> DB
```

## 三、<span id="deployment">部署与本地预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[**MacOS**](https://www.apple.com/macos/) 的[三个双击入口](./部署/MacOS/README.md)分别负责发布 Worker、更新 Pages 和本地预览。仅查看界面请用[本地预览](#macos-preview)。前两个入口会改变线上资源，发布后的健康检查失败不会自动撤销远端变更。

### 3.1、<span id="cloudflare-worker">Cloudflare Workers</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

核对[部署设置](./部署/Cloudflare/deploy.settings.json)中的 Cloudflare 账户、Worker 名称、D1 名称及可选独立域名。双击 [Worker 发布入口](./部署/MacOS/【MacOS】🚀部署到Cloudflare.command)，确认后复用 [**Wrangler**](https://developers.cloudflare.com/workers/wrangler/) 授权。缺少授权时可在交互模式确认登录。配置页可用 ← 返回，首次接管既有同名 Worker 须输入全大写 `YES`。[Worker 配置](./部署/Cloudflare/wrangler.json)

```mermaid
flowchart TD
    Settings["核对配置与依赖"] --> Ready{"授权及归属通过？"}
    Ready -->|否| Stop["停止发布"]
    Ready -->|是| DB["复用或创建专属 D1"]
    DB --> Build{"测试与构建通过？"}
    Build -->|否| Stop
    Build -->|是| Migrate["应用 D1 迁移"]
    Migrate --> Deploy["发布 Worker 和网页，按需绑定域名"]
    Deploy --> Verify{"HTTPS 健康检查通过？"}
    Verify -->|否| Check["核对线上状态和日志"]
    Verify -->|是| Save["保存部署记录和入口地址"]
```

### 3.2、<span id="cloudflare-pages">Cloudflare Pages</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

业务或网页有更新时先发布 Worker。双击 [Pages 发布入口](./部署/MacOS/【MacOS】🌐部署Pages入口.command)，核对当前账户、已存在的 Pages 项目和 `DEVICE_SERVICE` 绑定。接管确认页可用 ← 返回，首次接管须输入全大写 `YES`。健康检查通过后更新公开入口、部署收据及本地快捷方式。[Pages 配对设置](./部署/Cloudflare/Pages/README.md)

```mermaid
flowchart TD
    Existing{"依赖、归属和现有项目核对通过？"} -->|是| Build["构建 Pages 转发入口"]
    Existing -->|否| Stop["停止，保留原入口"]
    Build --> Publish["部署并绑定现有 Worker"]
    Publish --> Health{"生产域 API 健康？"}
    Health -->|是| Shortcut["更新访问入口和快捷方式"]
    Health -->|否| Inspect["保留本地记录，检查线上状态"]
```

### 3.3、<span id="macos-preview">MacOS 本地预览</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双击 [本地预览入口](./部署/MacOS/【MacOS】🧪本地预览.command)，确认后构建二维码与三维场景，初始化本地 D1 并启动 `127.0.0.1:8787`。按 Ctrl+C 停止。**本地页面的扫码入口会跳转到已配置的[公开 HTTPS 站点](https://jobs-device-info-pages.pages.dev/)后生成二维码**，手机无法访问电脑的回环地址。本机调试可用[联调脚本](./测试/README.md)。

```mermaid
flowchart TD
    Run{"确认预览且依赖就绪？"} -->|否| Stop["取消或修复依赖"]
    Run -->|是| Assets["构建本地网页资源"]
    Assets --> LocalDB["迁移本地 D1"]
    LocalDB --> Serve["启动 127.0.0.1:8787"]
    Serve --> Check["打开页面并验证本机接口"]
```

<span id="cloudflare-release-rollback">恢复已知发布版本</span>时，分别核对 Worker 活动版本或 Pages 生产部署，并验证公开地址与 API。涉及数据库迁移时另行核对 D1 恢复点。[Workers 回滚](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/) · [Pages 回滚](https://developers.cloudflare.com/pages/configuration/rollbacks/)

## 四、<span id="versions">技术栈与版本</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 层级 | 声明与版本 | 用途 |
| --- | --- | --- |
| 项目 | [JobsDeviceInfo 1.0.0](./package.json) | 电脑与手机共用一个 Web 客户端 |
| Web | 原生 [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript)、[**qrcode**](https://github.com/soldair/node-qrcode) `1.5.4`、Three.js `0.180.0` | 交互、二维码和三维渲染 |
| 服务端 | [Worker](./部署/Cloudflare/wrangler.json) 与 [Pages](./部署/Cloudflare/Pages/wrangler.json) 兼容日期 `2026-10-28` | 请求转发、设备回传与 D1 会话 |
| 系统回传 | [**asn1js**](https://github.com/PeculiarVentures/ASN1.js) `4.0.0`、[**pkijs**](https://pkijs.org/) `4.0.1`、[**fast-xml-parser**](https://github.com/NaturalIntelligence/fast-xml-parser) `5.11.2` | CMS 签名与 XML 解析 |
| 构建与发布 | [**Node.js**](https://nodejs.org) `≥22.13.0`、[**esbuild**](https://esbuild.github.io/) `0.28.2`、Wrangler `4.154.0` | 运行脚本、构建浏览器模块与发布 |
| 测试 | Node.js 测试运行器、[**jsQR**](https://github.com/cozmo/jsQR) `1.4.0` | 接口、设备识别、二维码解码 |

[依赖清单](./package.json) · [依赖锁](./package-lock.json) · [构建与许可](./工具/README.md) · [型号资料来源](./代码/项目代码/后端/Worker/资料/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
