# JobsDeviceInfo 资产盘点

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、迁移前基线](#jobs-toc-heading-2)
- [二、当前入口与差异](#jobs-toc-heading-3)
- [三、验证记录与待核项](#jobs-toc-heading-4)
- [四、工程规模与口径](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

2026-12-14 对照迁移前源码与本地构建核查。采集站是一张响应式网页，电脑与手机共用。独立的 Pages 入口绑定同一 Worker。第一节保留迁移前定位，第二节起记录当前实现和验收范围。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、迁移前基线 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 入口 | 默认行为与生命周期 | 持久化 | 迁移前位置 |
| --- | --- | --- | --- |
| 首页、配对、扫码 | 普通首页恢复会话，电脑按需生成二维码，手机同意后认领。本机预览生成前跳到已配置的公开站 | 配对片段只进页面内存，各端独立 Cookie | public/index.html、app.js、qr-code.js |
| 本机采集 | 识别系统，可更正。苹果 Safari 可选系统确认，其他端提交浏览器允许的字段，须主动同意 | D1 会话固定 15 分钟，按访问及定时任务清理 | public/device-capabilities.js、src/ |
| 结果、复制、补录和删除 | 保留来源与缺值提示，单项和全部复制，九项可补录，系统回传只读。删除失败隐藏并重试 | 设备信息不进浏览器持久存储 | public/app.js、src/index.js、migrations/、data/ |
| 本地演示 | 接口超时或失败自动显示示例，每 10 秒重试，服务恢复后替换 | 示例留在内存，不自动上传 | public/app.js |
| 预览、Worker 和 Pages 发布 | MacOS 三个独立入口，预览仅监听回环。Pages 转发到 Worker，复用数据库 | 归属记录和本地测试数据保留在原项目根 | 根 .command、scripts/、pages/、wrangler.json |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、当前入口与差异 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 入口与实现 | 默认行为、状态和生命周期 | 差异与验证 |
| --- | --- | --- |
| [首页、配对](../../代码/项目代码/前端/Web/JavaScript/app.js) | 普通进入恢复当前会话。生成二维码后等待认领，手机端清除地址中的配对片段，配对码只留在内存，认领后两端分别持有 Cookie。 | 电脑增加“采集本机信息”和返回入口。新码认领前只查连接状态，已实测已有旧 Cookie 时隐藏旧结果、补录与清除操作。 |
| [三维手机](../../代码/项目代码/前端/Web/JavaScript/device-model.js)与[场景控制](../../代码/项目代码/前端/Web/JavaScript/device-scene.js) | 空闲漂浮，等待时扫描，收到结果后显示勾选。演示和错误各有图案。拖动、方向键、暂停、复位只影响本页，不持久化。 | 新增状态驱动的同源三维模块。屏幕纹理只接收状态，离屏停止连续绘制。已验减少动态效果、触摸、键盘和恢复。 |
| [静态预览](../../代码/项目代码/前端/Web/JavaScript/device-preview.svg)与[页面布局](../../代码/项目代码/前端/Web/JavaScript/styles.css) | 初始显示示意图，成功绘制后切换画布。无 WebGL 2 或绘制中断时回退，图形上下文恢复后尝试重绘。 | 已验无 WebGL 时仍能采集、查看和清除，窄屏与深浅主题下可操作。 |
| [本机识别](../../代码/项目代码/前端/Web/JavaScript/device-capabilities.js)和[同源回传](../../代码/项目代码/后端/Worker/README.md) | 用户可纠正系统，切换采集方式后重新同意。D1 会话从创建起 15 分钟有效。等待时每 4 秒轮询，隐藏时暂停，返回立即刷新。 | 保留苹果系统确认与浏览器两条路径。已验模拟签名回传、浏览器回传和双端权限。 |
| [结果、复制、补录、清除](../../代码/项目代码/前端/Web/JavaScript/index.html) | 16 项字段标出来源和缺值原因，9 项可按权限补录。结果留在短期会话，清除失败先隐藏，再在本页恢复连接时重试。 | 已验手工来源、逐项与整份复制、对话框焦点、断网补删。关闭本页后无法保证继续重试。 |
| [本地演示](../../代码/项目代码/前端/Web/JavaScript/README.md) | 接口失败时显示示例，每 10 秒重试，联网后退出。示例和修改只在内存，不自动上传。 | 已验离线操作、恢复与真实数据隔离。 |
| [构建](../../工具/README.md)、[预览与发布](../../部署/README.md) | 构建目录与源码分开，两个网页包复用同一清单。项目根仍保存本地状态和发布归属。 | 脚本和快捷方式移入 `部署/MacOS/`，云端配置移入 `部署/Cloudflare/`。已验改名、空格路径、跨目录启动与只读检查，未发布。 |

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、验证记录与待核项 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 范围 | 2026-12-14 的本地结果 |
| --- | --- |
| [可重复运行的测试](../../测试/README.md) | 38 项自动测试通过。独立临时 D1 应用 4 份迁移，109 项回环接口联调通过。使用测试数据与临时自签名 CMS。 |
| 构建与发布清单 | Worker 试打包、Pages 构建通过。两个输出目录的 10 份网页资源逐字节相同，本机服务返回的 10 份资源也与构建一致。Pages 另含路由和转发脚本。 |
| [MacOS 入口](../../部署/MacOS/代码地图/README.md) | 3 个脚本均通过语法与 `--check`。隔离副本离线安装锁定依赖后，从工程外启动预览，验证健康、静态资源与停止后端口释放。 |
| 浏览器专项复验 | 本地 Chrome 模拟电脑与手机，10 组流程通过。测试域名请求只转到回环服务，二维码在浏览器中绘制后解码。剪贴板替身验证内容，实际对话框和焦点在浏览器核对。 |
| 图形与布局 | 320 至 1440 像素视口、深浅色、拖动、复位、暂停与恢复、离屏停绘、减少动态效果、图形上下文丢失与恢复、无 WebGL 回退通过。 |
| 待核项 | 本轮未更新云端。历史线上验证不覆盖本次改版。需另验新版真机扫码、苹果系统安装终态、Android 与鸿蒙实机字段、移动网络和系统剪贴板。 |

本地预览点“前往线上生成二维码”会离开本机服务。查看新界面可直接使用[本地预览](../../部署/MacOS/【MacOS】🧪本地预览.command)与“采集本机信息”。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、工程规模与口径 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前版本见[依赖表](../../README.md#versions)。本地 Git 历史从 `bb85d4b`（2026-10-29）到 `513a1ee`（2026-12-14），共 8 次提交、1 位作者。最早提交只反映本地可见历史。以下统计包括本次未提交修改。

| 层次 | 文件 | 物理行数 | 占比 |
| --- | ---: | ---: | ---: |
| 前端、Worker、SQL 迁移 | 15 | 3,203 | 38.23% |
| 自动测试与回环联调 | 6 | 1,426 | 17.02% |
| 部署脚本、配置、构建工具及依赖声明 | 13 | 3,749 | 44.75% |
| 合计 | 34 | 8,378 | 100% |

```mermaid
pie showData
    title 自维护文件物理行数
    "产品与迁移" : 3203
    "测试与联调" : 1426
    "部署与工具" : 3749
```

以 `wc -l` 计，包含空行和注释，排除文档、静态图、资料表、锁文件、过滤器、第三方和生成内容。单页共 1 个业务入口，复制对话框不单计页面。[服务端接口表](../../代码/项目代码/后端/Worker/README.md)按方法与路径区分 10 个业务接口，另有健康检查。1 个业务 Worker 和 1 个 Pages 转发入口共用 D1，1 张会话表、2 张限流辅助表，按访问与定时任务清理。未做线上容量或吞吐量评测。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
