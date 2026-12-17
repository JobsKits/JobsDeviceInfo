# JobsDeviceInfo 部署与预览

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、选择入口](#jobs-toc-heading-2)
- [二、发布顺序与状态](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

从 [**MacOS**](https://www.apple.com/macos/) [脚本目录](./MacOS/README.md)选择目标。只看界面时选择本地预览。后两项会更改 [**Cloudflare**](https://developers.cloudflare.com/) 线上资源。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、选择入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 目标 | 双击入口 | 影响 |
| --- | --- | --- |
| 本机预览 | [本地预览](./MacOS/【MacOS】🧪本地预览.command) | 构建网页并迁移本地数据库，监听 `127.0.0.1:8787`。扫码按钮会转到配置的公网地址。 |
| 网页与采集服务 | [部署到 Cloudflare](./MacOS/【MacOS】🚀部署到Cloudflare.command) | 构建、测试、迁移云端 D1、更新 Worker，按配置处理域名。 |
| 已有 Pages 域名 | [部署 Pages 入口](./MacOS/【MacOS】🌐部署Pages入口.command) | 复用现有 Worker，验证成功后更新[公开地址](./Cloudflare/public-site.json)和[快捷方式](./MacOS/打开线上采集站.webloc)。 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、发布顺序与状态 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 修改[产品代码](../代码/项目代码/README.md)后先发布 Worker。使用 Pages 域名时再运行 [Pages 入口](./Cloudflare/Pages/README.md)，以便下次本地预览跳到该域名。仅更新 Pages 无法替换 Worker 里的页面。
- 双击后先看脚本说明，直接回车执行，输入其它字符后回车取消。命令行可带 `--check` 只读检查。遇到接管提示先核对账户、资源和项目归属，只有确认后才输入全大写 `YES`。
- 项目根保留 `.wrangler/state/`、`.deploy/`、`.deployment.json` 和 `.pages-deployment.json`。不要把本机测试数据、授权或发布记录复制到公开包。若移动整个项目，先重新核对归属。
- 远端发布后健康检查失败时，先核对线上当前版本与本地日志。需要恢复时参阅[回滚说明](../README.md#cloudflare-release-rollback)。

[MacOS 脚本地图](./MacOS/代码地图/README.md) · [Cloudflare 配置地图](./Cloudflare/代码地图/README.md) · [构建工具](../工具/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
