# JobsDeviceInfo · [**MacOS**](https://www.apple.com/macos/) 预览与发布

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与流程](#flow)
- [二、运行前检查](#check)
- [三、结果与排查](#results)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

只看页面时双击[本地预览](./【MacOS】🧪本地预览.command)。正式更新网页或接口时，先[发布 Worker](./【MacOS】🚀部署到Cloudflare.command)，再[更新 Pages 入口](./【MacOS】🌐部署Pages入口.command)，让本机扫码跳转地址和[线上快捷方式](./打开线上采集站.webloc)指向已验证的公开站点。

## 一、<span id="flow">入口与流程</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

三个脚本都从自身位置定位[项目根目录](../../README.md)。保留整份项目，双击后先阅读影响范围，直接回车执行，输入任意字符后回车取消。云端发布会变更指定的 [**Cloudflare**](https://developers.cloudflare.com/) 资源。接管未匹配本地归属记录的已有项目时，核实目标后须输入全大写 `YES`。

```mermaid
flowchart TD
    A["选择脚本"] --> B{"启动操作"}
    B -->|帮助、只读检查或取消| C["退出，不发布"]
    B -->|确认执行| D{"检查环境和配置"}
    D -->|失败或拒绝安装| C
    D -->|本地预览| L["构建网页并迁移本机 D1"]
    L --> M["启动 127.0.0.1:8787"]
    M -->|Ctrl+C| N["停止预览，保留本地数据"]
    D -->|Worker| W["选网络，核对授权、账户与 Worker 归属"]
    D -->|Pages| P["核对归属、授权、已有项目和绑定"]
    W -->|取消或归属不明| C
    P -->|取消或不匹配| C
    W --> X["复用或创建 D1，构建网页、测试和试打包"]
    X -->|通过| Y["应用远程迁移，发布 Worker，检查可选域名绑定"]
    P --> Q["选择检查线路，构建并校验全路径路由"]
    Q -->|通过| R["更新 Pages 的 main 分支"]
    Y --> H{"健康检查通过？"}
    R --> H
    H -->|是| S["更新相应记录和公开地址，按设置打开网页"]
    H -->|最多六次仍失败| F["停止，核查云端实际状态"]
    X -->|失败| F
    Q -->|失败| F
```

## 二、<span id="check">运行前检查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在本目录用 [**zsh**](https://www.zsh.org/) 执行下列只读检查。可换成 `--help` 查看各自参数。检查不登录、建库或发布，也不验证远端是否可用。

```shell
zsh "./【MacOS】🧪本地预览.command" --check
zsh "./【MacOS】🚀部署到Cloudflare.command" --check
zsh "./【MacOS】🌐部署Pages入口.command" --check
```

- 需要 [**Node.js**](https://nodejs.org/) 22.13 及以上和 [**npm**](https://www.npmjs.com/)。直接依赖按[项目声明](../../package.json)逐项核对，包含 [**Three.js**](https://threejs.org/) 和 [**Wrangler**](https://developers.cloudflare.com/workers/wrangler/)。预览和 Worker 遇到依赖不齐时另行确认，按[锁文件](../../package-lock.json)从 [npm 官方仓库](https://registry.npmjs.org/) 执行 `npm ci --ignore-scripts`，重建 `../../node_modules/`。Pages 缺依赖直接停止。
- 核对[部署设置](../Cloudflare/deploy.settings.json)和 [Pages 绑定](../Cloudflare/Pages/wrangler.json)。Worker 可交互登录，账户未指定时需用 [**fzf**](https://formulae.brew.sh/formula/fzf) 选择。用 ↑、↓ 移动，回车确认，Esc 取消，← 返回上一配置页。Pages 只复用既有授权和已创建项目。两个云端脚本的 `--deploy` 会实际发布，仅供已确认目标时使用，非交互缺授权或需要接管时停止。
- 默认 `JOBS_DEVICE_HEALTH_NETWORK=direct`。Worker 检测到系统静态 HTTPS 代理且未指定模式时，可在交互菜单选择。选择 `system-proxy` 后，仅健康检查与 Worker 域名绑定的 [**curl**](https://curl.se/) 请求经过该代理，代理故障会影响相应步骤。请求结束即恢复，另测无显式代理的连通性，不改系统设置。设置 `JOBS_DEVICE_NO_OPEN=1` 可跳过自动打开浏览器。

## 三、<span id="results">结果与排查</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **预览**使用 [本机地址](http://127.0.0.1:8787/)，数据库沿用 `../../.wrangler/state/`。浏览器打开早于监听就绪时稍后刷新。端口被占用时先核对占用进程。手机扫码会跳转[配置的公开站点](../Cloudflare/public-site.json)再创建配对。只在本机联调时使用本机浏览器采集入口。
- **发布**按[代码地图](./代码地图/README.md)中的职责分别写入 Worker 或 Pages 记录。网页由 Worker 提供，Pages 通过 `DEVICE_SERVICE` 转发。仅发布 Pages 不会更新线上网页。核对 `/api/health` 后再测试手机扫码与回传，代理线路通过不能证明手机网络可用。
- **失败**时查看终端打印的系统临时目录日志。Worker 和预览使用脚本同名日志，Pages 使用独立的 `JobsDevicePages.*` 目录。构建目录混入未知文件时先检查来源。授权、域名冲突或检查失败时停止后续步骤，已创建的数据库、已执行的迁移或已发布的版本可能仍在。按 [Worker 回滚](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)或 [Pages 回滚](https://developers.cloudflare.com/pages/configuration/rollbacks/)分别核对目标版本，另行核对 [D1 恢复点](https://developers.cloudflare.com/d1/reference/time-travel/)及兼容性。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
