# JobsDeviceInfo Pages 入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、更新与配置](#jobs-toc-heading-2)
- [二、验收与边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[**Cloudflare Pages**](https://developers.cloudflare.com/pages/) 默认域入口：[设备采集站](https://jobs-device-info-pages.pages.dev/)。它通过 [Service Binding](https://developers.cloudflare.com/pages/functions/bindings/#service-bindings) 调用本账户现有 `jobs-device-info` Worker。网页、API、描述文件下载和系统回调均使用 Pages 当前域名，手机不请求旧的 `ccwu.cc` 域名。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、更新与配置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 作用 |
| --- | --- |
| `worker.js` | 原样传递 Request 与 Response，保留原始地址、Cookie、状态和回传正文；内部绑定异常时返回 503。 |
| [wrangler.json](./wrangler.json) | 专属 Pages 项目、兼容日期、受控输出目录和 `DEVICE_SERVICE` 绑定。账户从[部署设置](../deploy.settings.json)读取。 |
| [build-pages.mjs](./build-pages.mjs) | 复用网页构建，在项目根生成 `.pages-build/_worker.js` 与全路径 `_routes.json`，拒绝符号链接及未知生成文件。 |

- 业务源码或网页资源修改后，先运行 [Worker 部署脚本](../../MacOS/【MacOS】🚀部署到Cloudflare.command)。Pages 只提供访问入口，实际资源和业务仍由原 Worker 负责，D1 和原清理任务继续使用。

- 双击 [Pages 部署脚本](../../MacOS/【MacOS】🌐部署Pages入口.command)，直接回车执行，输入其它字符后回车取消。它复用已安装的依赖和 [**Wrangler**](https://developers.cloudflare.com/workers/wrangler/) 既有授权，不安装、升级、登录或创建项目。发布前精确核对账户、现有 Pages 项目和 `DEVICE_SERVICE` 名称。

- 项目根 `.pages-deployment.json` 必须与账户、Pages 项目、Worker 服务及项目真实目录匹配。缺失或不匹配时非交互模式停止，交互模式须核对目标后输入全大写 `YES`。脚本不会创建项目或使用强制覆盖参数。打包不包含此本机归属记录。

- 健康 JSON 验证通过后，写 Pages 独立部署记录、[公开站点配置](../public-site.json)和[线上快捷方式](../../MacOS/打开线上采集站.webloc)，不修改原 Worker 的 `.deployment.json` 与域名绑定。Worker 脚本可能重新写入其公开地址，因此更新后端后应再运行 Pages 入口脚本，并重新构建本地预览以使用新地址。

从本目录运行只读检查。

```shell
zsh '../../MacOS/【MacOS】🌐部署Pages入口.command' --check
```

以下命令会**发布到生产项目**。确认目标和归属后才运行。

```shell
JOBS_DEVICE_NO_OPEN=1 \
  JOBS_DEVICE_HEALTH_NETWORK=direct \
  zsh '../../MacOS/【MacOS】🌐部署Pages入口.command' \
  --deploy
```

`--help` 和 `--check` 仅做本地读取，不联网或写日志。正常执行后在系统临时目录显示独立日志位置。默认健康检查显式禁用代理；选择 `JOBS_DEVICE_HEALTH_NETWORK=system-proxy` 时，只给检查用 curl 动态传入现有系统 HTTPS 代理，并额外记录短时直连结果；不固定端口或修改系统设置。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验收与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

既有线上版本曾通过 API 与配对联调、IPv4 和 IPv6 资源核对，未向生产提交测试硬件编号。用户已确认真机 UDID、IMEI 回传并在电脑显示。当前系统端安装提示对应的 301 返回方式仍需真机复验。网络、回传和安装分别记录。本地构建不能证明公开站点已更新，当前范围见[资产盘点](../../../项目相关报告/资产盘点/README.md)。

所有路径均由入口 Worker 处理，`_worker.js` 和路由配置不作为普通静态源码公开。绑定调用保留原始地址和请求体，不向手机下发原 Worker 地址，也不转向第三方反向代理。原站点同意、会话隔离、CMS 签名与 Challenge 校验保持生效，详见[服务端说明](../../../代码/项目代码/后端/Worker/README.md)。Pages Functions 与 Worker 调用受账户现有额度约束，不承诺无上限免费。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
