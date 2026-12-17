# JobsDeviceInfo Cloudflare 部署代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、源码与输入](#jobs-toc-heading-2)
- [二、配置命令与校验记录](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[**MacOS**](https://www.apple.com/macos/) [脚本](../../MacOS/README.md)负责交互和命令编排。本目录管理 [**Cloudflare**](https://developers.cloudflare.com/) 资源配置及安全检查。下文以项目根为生成文件的位置基准。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、源码与输入 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 作用 |
| --- | --- |
| [deploy.settings.json](../deploy.settings.json) | 部署目标账户、Worker 名称、D1 名称、可选完整域名。 |
| [wrangler.json](../wrangler.json) | [**Wrangler**](https://developers.cloudflare.com/workers/wrangler/) 模板。指向[产品入口](../../../代码/项目代码/后端/Worker/index.js)、[迁移目录](../../../代码/项目代码/后端/Worker/迁移/)与构建后的 `.web-build/`。 |
| [deploy-config.mjs](../deploy-config.mjs) | 核对配置和已安装包版本，验证账户列表、数据库 ID、资源归属和发布地址。按新配置所在目录重算相对路径。 |
| [domain-binding.mjs](../domain-binding.mjs) | 仅为配置的完整域名预览绑定。若需移除、覆盖或变更其它域名则停止。覆盖开关保持关闭。 |
| [Pages](../Pages/README.md) | 独立默认域经 `DEVICE_SERVICE` 绑定调用现有 Worker。 |
| [public-site.json](../public-site.json) | 仅含公开站点 URL，供[网页构建](../../../工具/README.md)打包。改动后重新构建或重启本地预览。 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、配置命令与校验记录 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[配置处理器](../deploy-config.mjs)为 Worker 的部署和本地预览提供内部辅助，通常无需手工调用。`check`、`check-deps`、`settings`、`accounts`、`assert-account`、`database-id`、`url`、`owns-worker` 只读取其输入；`config` 写 `.deploy/wrangler.json`；`upload-config` 写无自动域名覆盖的 `.deploy/worker-upload.json`；`mark-pending` 写同账户、同 Worker、同绝对项目目录的待完成记录；`bind-domain` 执行上述安全绑定；`save-deployment` 写 `.deployment.json` 和仅含线上根站 URL 的 `部署/Cloudflare/public-site.json`。不存在执行字符串或 `eval` 配置的路径。

`save-deployment <HTTPS根站URL> [direct|system-proxy|unknown] [true|false|unknown]` 的后两项分别表示选定检查线路、本机不注入显式代理的结果。未提供时记录 `checkedVia: "unknown"` 与 `directWithoutExplicitProxy: null`；每次保存均记录当前 `checkedAt` 并将独立手机验收标为 `mobileVerified: false`，保留旧记录的其它有效字段。仅在部署入口选定线路的健康 JSON 检查通过后调用；代理成功后还会额外进行 3 秒连接 / 6 秒总超时的无显式代理检查，其失败只影响记录与警告，不撤销已经完成的发布或改变退出码 0 的含义。

常规配置检查和本地联调不读取 Cloudflare 授权凭据。独立域名绑定工具仅在运行时读取 Wrangler 授权，保留在进程内存，经标准输入交给请求程序访问官方 API，不输出或保存凭据。部署及预览的真实验证范围见[资产盘点](../../../项目相关报告/资产盘点/README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
