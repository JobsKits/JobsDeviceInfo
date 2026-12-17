# JobsDeviceInfo 网页构建工具

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本地构建](#jobs-toc-heading-2)
- [二、公开文件与许可](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[产品前端](../代码/项目代码/前端/Web/JavaScript/README.md)和[部署配置](../部署/Cloudflare/代码地图/README.md)分别维护。[build-assets.mjs](./build-assets.mjs)从自身位置定位工程，按清单构建网页。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、本地构建 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

项目根使用 [**Node.js**](https://nodejs.org/) `≥22.13.0`。首次准备或依赖锁有更新时用 `npm ci` 安装[锁定依赖](../package-lock.json)。在根目录按用途运行下列命令。

| 命令 | 输出 |
| --- | --- |
| `npm run build:assets` | 生成 `.web-build/`，供本地预览和 Worker 绑定 |
| `npm run build` | 重建网页并试打包 Worker，结果写入 `.build/`，不发布 |
| `npm run build:pages` | [Pages 构建入口](../部署/Cloudflare/Pages/build-pages.mjs)重建相同网页，加入转发模块和路由，写入 `.pages-build/` |
| `npm run db:local`、`npm run dev` | 依次迁移本地数据库、构建并启动预览，修改前端后重新构建并刷新或重启预览 |

[双击预览与发布](../部署/README.md) · [配置、域名及归属记录](../部署/Cloudflare/代码地图/README.md) · [本地验证](../测试/README.md)

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、公开文件与许可 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 仅复制页面、样式、业务脚本、设备能力模块、静态示意图、图标与[公开站点地址](../部署/Cloudflare/public-site.json)。保持源文件与上传目录分离。
- [**esbuild**](https://esbuild.github.io/) 从 [qr-entry.mjs](../代码/项目代码/前端/Web/JavaScript/qr-entry.mjs) 和 [device-scene.js](../代码/项目代码/前端/Web/JavaScript/device-scene.js) 分别构建二维码与 [**Three.js**](https://threejs.org/) 模块。两者均由本站提供。
- 根据依赖包内原文合并 `qrcode`、`dijkstrajs`、`three` 许可到 `vendor-licenses.txt`。前端源码目录保留的旧 `qr-code.js` 与旧许可文件不参与构建，勿在生成文件上开发。
- 两个网页输出目录遇到清单外文件、链接或非普通文件时会停止。先核对异常文件归属，避免把配置、日志、凭据或本地状态公开。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
