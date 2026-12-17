# JobsDeviceInfo · [**MacOS**](https://www.apple.com/macos/) 部署代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、脚本职责](#scripts)
- [二、验证边界](#verification)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[双击入口与流程](../README.md#flow)由三个 [**zsh**](https://www.zsh.org/) 脚本独立执行。各自从真实脚本路径向上两层定位项目，运行状态留在项目根目录。

## 一、<span id="scripts">脚本职责</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 关键调用 | 输出及边界 |
| --- | --- | --- |
| [本地预览](../【MacOS】🧪本地预览.command) | `build_preview_assets` → `prepare_local_database` → `start_preview` | [网页构建](../../../工具/build-assets.mjs)写入 `../../../.web-build/`。迁移与开发服务共用[本地模板](../../Cloudflare/wrangler.json)和 `../../../.wrangler/state/` |
| [Worker](../【MacOS】🚀部署到Cloudflare.command) | `check_worker_ownership` → `prepare_database` → `validate_and_migrate` → `deploy_and_verify` | [配置助手](../../Cloudflare/deploy-config.mjs)按模板生成 `../../../.deploy/` 下的配置，上传时清空路由并委托[域名校验](../../Cloudflare/domain-binding.mjs)单独处理。健康检查通过后写 `../../../.deployment.json` 和[公开地址](../../Cloudflare/public-site.json) |
| [Pages](../【MacOS】🌐部署Pages入口.command) | `load_target_config` → `confirm_project_ownership` → `check_remote_target` → `build_pages_entry` → `deploy_pages_entry` → `verify_pages_health` → `save_pages_result` | [Pages 构建](../../Cloudflare/Pages/build-pages.mjs)在 `../../../.pages-build/` 组装网页和[转发入口](../../Cloudflare/Pages/worker.js)。成功后写 `../../../.pages-deployment.json`、公开地址与[快捷方式](../打开线上采集站.webloc) |

## 二、<span id="verification">验证边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 从工程外执行[三个只读入口](../README.md#check)，核对[项目依赖](../../../package.json)、源码和配置寻址。对复制到新位置的工程，Pages 原归属记录不会自动匹配。
- [本机联调](../../../测试/联调/verify-local.mjs)只面向回环服务。构建和本地接口验证不覆盖真实账户权限、远程数据库迁移、域名变更和真机采集。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
