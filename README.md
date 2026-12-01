# JobsDeviceInfo

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、最快使用](#jobs-toc-heading-2)
- [二、环境、命令和部署范围](#jobs-toc-heading-3)
- [三、采集、签名和保存边界](#jobs-toc-heading-4)
- [四、本地预览、网络回退与验证](#jobs-toc-heading-5)
- [五、目录和接口](#jobs-toc-heading-6)
  - [原生 iOS 设备信息页接入](#jobs-toc-heading-7)
- [六、工程规模和依赖](#jobs-toc-heading-8)
- [七、日志和配置撤回](#jobs-toc-heading-9)
- [八、发布版本恢复](#cloudflare-release-rollback)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

面向自己与已明确同意的设备使用者，支持 [**iPhone / iPad**](https://support.apple.com/zh-cn/102400)、[**Android**](https://developer.android.com/) 和 [**HarmonyOS（鸿蒙，含 3）**](https://developer.huawei.com/consumer/cn/harmonyos/) 扫码采集、手机查看与电脑同步。苹果设备通过系统描述文件回传可用标识；Android、鸿蒙通过浏览器确认回传可公开的基础信息。网页与后端一起运行在 [**Cloudflare Workers**](https://developers.cloudflare.com/workers/)，短期结果保存在独立 [**D1**](https://developers.cloudflare.com/d1/) 数据库。

维护者：Jobs。状态：可部署、持续维护。**支持扫码不等于每个系统都开放硬件编号；本机测试不能代替三端真机验收。**

**当前线上入口：[设备采集站](https://jobs-device-info-pages.pages.dev/)。** [**Cloudflare Pages**](https://developers.cloudflare.com/pages/) 经内部绑定复用原 Worker 与 D1。用户已确认苹果真机 UDID、IMEI 回传并在电脑显示结果；三端新版流程、苹果系统安装终态和手机 4G 网络仍须分别进行真机验收。

验收要求为**手机不开启 VPN 也能使用**。现有 `device.jobsgo.ccwu.cc` 与 `jobsdevices.ccwu.cc` 均未通过用户手机访问测试，电脑仅经代理可访问；该现象不能直接证明整个 `ccwu.cc` 后缀被阻断。用户没有其它域名或公网服务器，因此新增专属 Pages 默认域作为入口，不另购域名、不改套餐；原 Worker、D1 和域名绑定保留。跨域切换时需在当前 Pages 网站重新生成二维码；页面可达与系统回传成功分别验收。

| 能力 | 当前行为与入口 |
| --- | --- |
| 三端设备采集 | iPhone / iPad 在 Safari 确认描述文件；Android、鸿蒙在浏览器同意后回传基础信息，无需下载苹果描述文件。 |
| 系统识别 | 自动识别可见系统线索，允许用户纠正。华为品牌或 Android 兼容 UA 不直接证明鸿蒙版本；无法确定的版本不猜测。 |
| 采集方式 | 苹果 Safari 可选系统确认或浏览器基础信息；其它手机浏览器可采集基础信息，电脑也提供本机浏览器信息入口。 |
| UDID | 接收系统通过 Profile Service 返回的 UDID；普通网页无法直接读取。 |
| IMEI | 合法值展示，规范分组格式归一化；未返回或格式无法识别时明确提示，不保存异常原值，可手动补录并标记来源。**不承诺所有系统、机型返回 IMEI。** |
| 信息与缺值原因 | 展示系统、浏览器、屏幕及可用型号 / 版本等信息；硬件字段逐项标明未开放、未提供或不适用，保留 UDID、IMEI、IMEI2、ICCID、MEID、序列号、型号号码、SEID、产品标识与构建号，不伪造编号。 |
| 结果操作 | 点击字段名称或数值复制并弹确认框；支持复制全部、补录缺失字段、清除会话。系统回传、浏览器信息、用户选择、手动填写和资料映射分别标明来源。 |
| 电脑与手机配对 | 电脑页面显示二维码，三端手机扫码确认并回传后，电脑同步显示收到的结果。 |
| 一键更新后端与网页 | 双击 [Worker 部署入口](<./【MacOS】🚀部署到Cloudflare.command>)，检查依赖和测试，复用专属数据库，再发布 Worker 与网页资源。 |
| Pages 入口 | 双击 [Pages 部署入口](<./【MacOS】🌐部署Pages入口.command>)，更新已存在的专属 Pages 薄入口，验证直连并更新本地预览地址与快捷方式；不重复发布后端。 |
| 本地预览 | 双击 [预览入口](<./【MacOS】🧪本地预览.command>)，仅启动本机服务与本地数据库。 |
| API 离线回退 | 请求失败或超时后展示明确标记的本地演示状态；恢复成功请求后自动切回服务端。演示状态不会生成假的描述文件。 |
| 隐私范围 | 每次会话 15 分钟，浏览器仅能访问自己的结果；不提供公开设备列表。 |

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、最快使用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

当前已部署的采集站：[https://jobs-device-info-pages.pages.dev](https://jobs-device-info-pages.pages.dev/)。可双击本文件夹的 [打开线上采集站](./打开线上采集站.webloc)，在电脑生成新二维码后用手机扫码。以下步骤用于重新部署和维护；真实系统回传仍须在手机上验收。

1、打开 [部署配置](./deploy.settings.json)，核对 `account_id`、`worker_name`、`database_name` 与可选 `custom_domain`。当前默认 Worker 与数据库均为 `jobs-device-info`；不复用账户里的其它服务或 `JobsGo` 数据库。独立域名只填完整主机名，不含协议、路径、端口或通配符。

2、双击 `【MacOS】🚀部署到Cloudflare.command`。先阅读内置说明；**直接回车执行，任意字符后回车取消**。需要安装本项目依赖时会再说明来源并确认。已有健康依赖直接复用，不升级系统工具链。

使用 Pages 入口时，后端或网页源码更新仍先执行上述 Worker 部署，再运行 `【MacOS】🌐部署Pages入口.command`，恢复本地预览与快捷方式到 Pages 地址。Pages 入口只通过内部绑定转发请求，不复制运行另一份后端；只运行 Pages 脚本不会更新 Worker 中的业务源码或网页资源。完整条件与配置见 [Pages 说明](./pages/README.md)。

3、命令行 [**Wrangler**](https://developers.cloudflare.com/workers/wrangler/) 授权与浏览器登录独立。若未授权，脚本引导打开 Cloudflare 官方登录页，由你亲自审阅并确认。已授权时直接复用，不要求再次登录。

4、部署后脚本优先检查已安全绑定的独立域名；未配置时检查 `https://<worker>.<account-subdomain>.workers.dev`。选定线路的 `/api/health` 通过后显示并打开地址，写入本目录 `.deployment.json`；选择代理时会额外进行一次短时、不注入显式代理的本机检查。URL 以实际部署输出为准，发布与线路检查成功不代表手机 4G 已可访问。

5、电脑页面生成二维码，用 iPhone、Android 或鸿蒙手机扫码；也可在手机直接打开 HTTPS 地址。先核对页面识别的系统，识别不准确时手动选择，再勾选采集说明。iPhone / iPad 用 [**Safari**](https://www.apple.com/safari/) 下载确认文件，在“设置 → 已下载描述文件”检查并安装；Android、鸿蒙点击回传浏览器信息即可，无需安装描述文件。配对模式下，手机回传后电脑页面自动显示同一份结果。**苹果描述文件下载不等于安装，仍须在系统设置确认。**

6、先查看各字段的缺值原因。需要补充时，展开补录区域，在本机“关于本机 / 关于手机”设置中核对后填写；不同品牌设置路径可能不同。支持上述九项，标明手动来源；系统值只读，推导信息按页面说明更正。点击名称或数值复制，成功或失败均弹对话框；无值不复制占位文字。**手动补录不等于自动读取。**

当前描述文件请求Apple官方已有示例的UDID、IMEI、ICCID、MEID、PRODUCT、VERSION、SERIAL。IMEI2、SEID、型号号码等仅在实际回传或手动补录时显示，不添加未经证实的属性。系统版本按Apple公开构建号与产品列表精确匹配时可自动推导，来源标记版本映射；未知不猜测。系统版本与构建号分开，型号名称来自[本地有来源的映射](./data/README.md)时明确标记。

查看已收到结果时，用同一浏览器打开普通首页；不要点击生成新二维码，它会替换当前会话。`#start-pair`入口遇到已完成会话时先恢复结果，不自动删除它。

Android、鸿蒙浏览器可回传浏览器公开的型号线索、系统线索、语言和屏幕参数等。浏览器隐藏型号或压缩版本时，结果会注明限制；鸿蒙 3 可能使用 Android 兼容 UA，不能把其中的 Android 版本作为鸿蒙版本。**普通网页不能自动读取 Android / 鸿蒙的 IMEI、IMEI2、ICCID、序列号或 SEID，也没有苹果 UDID；本项目不绕过系统权限。**

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、环境、命令和部署范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

部署与预览脚本使用 [**macOS**](https://www.apple.com/macos/) 自带 `/bin/zsh`；需要 [**Node.js**](https://nodejs.org/) 22.13 或更高版本及其自带 [**npm**](https://www.npmjs.com/)，建议使用 24 LTS 或更新的受支持版本。测试使用 Node 内置 `node:sqlite`，旧的 22.0～22.12 不满足本项目要求。没有 Node/npm 时停止并给出官方安装入口，不自动修改 [**Homebrew**](https://brew.sh/)、系统代理或 Shell 配置。

如果没有在配置中填写账户 ID，部署脚本使用 [**fzf**](https://github.com/junegunn/fzf) 选择已授权账户；回车确认，Esc 取消，空选不部署。已填写账户 ID 时无需此选择器。脚本不静默改选其它账户。

预览、Worker 和 Pages 入口的输入提示在支持样式的终端整段红色加粗，重定向时使用纯文本。首次接管既有项目时必须输入全大写 `YES`，区分大小写。

| 入口 / 参数 | 实际作用 |
| --- | --- |
| 部署脚本，无参数 | 显示说明并等待回车；可安装本项目缺失依赖、登录、建库、迁移和发布。 |
| 部署脚本 `--help` | 本地说明，不安装、不联网、不写日志。 |
| 部署脚本 `--check` | 本地 Node/npm、模板和直接依赖版本检查；不访问 Cloudflare、不改文件。 |
| 部署脚本 `--deploy` | 明确执行已审阅的部署，可用于自动化；无交互时依赖缺失、授权缺失或首次同名 Worker 接管均停止。 |
| 预览脚本，无参数 | 确认后安装缺失项目依赖、迁移本地 D1，启动 `127.0.0.1:8787`。 |
| 预览脚本 `--help` / `--check` | 本地说明 / 只读检查，无安装、远程请求或日志写入。 |

自动化或不需要打开浏览器时，可在进程环境设置 `JOBS_DEVICE_NO_OPEN=1`；这只跳过完成后的浏览器打开，不跳过安装、登录、接管或部署检查。

健康检查与安全域名绑定 API 的网络方式由 `JOBS_DEVICE_HEALTH_NETWORK=direct|system-proxy` 控制。默认 `direct`，不注入本次显式代理；系统底层网络路由保持原样。双击且发现已启用的静态 HTTPS 系统代理时，用 fzf 选择“直连 / 使用当前系统代理”；没有静态代理则按直连继续。显式选择 `system-proxy` 时动态读取系统地址与端口，仅给对应单条 curl 传 `--proxy`，不固定端口、不导出全局代理变量、不修改系统设置。请求结束即停止使用；下次选择 `direct` 可撤回本次显式代理。PAC 或无效静态代理不猜测替代线路，明确报错。

代理线路检查成功后，额外的本机检查显式传入 `--proxy '' --noproxy '*'`，连接超时 3 秒、总超时 6 秒，并验证健康接口 JSON；`direct` 模式成功时直接复用本次检查，不重复请求。`.deployment.json` 的 `validation` 分别记录 `checkedVia`、`directWithoutExplicitProxy`、`mobileVerified` 与 `checkedAt`。未提供验证参数时，方式记为 `unknown`、本机无显式代理结果记为 `null`，不推断成功；手机验收始终独立标为 `false`。原有部署记录的其它有效字段会保留。选定线路成功时退出码仍为 0；额外本机检查失败会明确警告，不把“Cloudflare 发布完成”写成“手机网络可用”。

在本文件夹内运行：

```shell
zsh './【MacOS】🚀部署到Cloudflare.command' \
  --check

zsh './【MacOS】🚀部署到Cloudflare.command'

zsh './【MacOS】🧪本地预览.command'

npm test

npm run build
```

缺少项目依赖时，脚本从 `https://registry.npmjs.org/` 执行 `npm ci --ignore-scripts`，版本由已随包提供的 `package-lock.json` 锁定；仅写本文件夹的 `node_modules`，不全局安装 Wrangler，不放开所有依赖的安装脚本。原生工具不可运行时构建会停止，须先检查对应已锁定包，不能用全量批准安装脚本绕过问题。

部署配置来源为 `deploy.settings.json` 和 `wrangler.json`；最终审阅配置写入 `.deploy/wrangler.json`，其中源码、静态文件和迁移目录均相对于该配置正确定位。重复部署精确复用指定名称的 D1；迁移由 Wrangler 记录已应用版本。未发现本地匹配部署记录、但远端已有同名 Worker 时，需要交互核对并输入 `YES` 才允许更新，避免覆盖其它项目。首次确认远端不存在或明确接管后写入 `.deploy/pending-deployment.json`，仅当账户、Worker 和项目绝对目录均匹配时允许中断后的重试；该文件不代表健康检查或部署已经成功。

发布会产生公开 Worker URL，并应用每 15 分钟一次的过期数据清理任务。配置 `custom_domain` 时仅绑定该完整主机名，其所属 Cloudflare 区域必须已激活；由 Cloudflare 生成所需 DNS 与 TLS，不覆盖现有记录、其它 Worker 或原站点。脚本先上传不含域名自动覆盖行为的 Worker 配置副本，再通过 Cloudflare 变更预览拒绝冲突、移除或配置外域名；最终绑定请求始终关闭既有 DNS 与其它服务覆盖。访问令牌只从既有 Wrangler 授权读取到进程内存，通过 curl 标准输入传给官方 API，不写文件、命令参数或日志。不更改套餐或自动开启付费方案，资源使用受账户现有额度和计费规则约束。

健康检查通过后，部署工具还会写入 `public/public-site.json`，其中仅包含无参数的线上 HTTPS 根站 URL。点击本机预览里的线上配对入口时，页面转到这个线上站点并生成可被手机访问的二维码；电脑留在该线上页面等待结果。线上网站直接使用自身站点地址，首次部署无需为此再次发布；之后更新部署时该公开配置一并打包。配对链接的随机凭据放在 URL fragment，不把 UDID、IMEI、Cookie 或服务端凭据写入二维码。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、采集、签名和保存边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1、**网页不能静默读取 UDID / IMEI**。苹果设备由用户同意后下载最小 Profile Service 描述文件，系统确认后回传；Android、鸿蒙由用户同意后提交浏览器公开信息。不会安装 MDM 管理、VPN、代理、根证书，也不读取通讯录、相册或定位。浏览器信息不代表硬件编号或设备身份认证。

2、下发的描述文件未使用站点签名证书进行 CMS 签名，手机可能显示“未签名”。这与回传签名是两件事：服务端要求设备回传 CMS 内容签名并校验其完整性。**目前没有验证签名者的 Apple 证书信任链，结果不能作为设备真实性、登录身份、支付或风控凭据。** 不要关闭 HTTPS 校验或绕过浏览器证书告警。

3、服务器仅保存白名单展示字段，不保存原始 CMS、证书和 XML。Cookie、回调 Token、Challenge 只以散列入库；一次回传后拒绝重放。直接采集结果需要当前浏览器的 HttpOnly Cookie；配对结果仅对发起配对的电脑会话与已加入的手机会话可见，配对凭据通过随机 fragment 传递。硬件编号不会进入地址查询参数或公开列表。

4、会话创建后 15 分钟逻辑过期，接口不再返回结果。接口访问会回收过期记录，后台每 15 分钟另行清理；无访问时物理回收通常在有效期后约 15 分钟触发，受平台调度影响。**清除当前记录不等于抹除 Cloudflare D1 的 Time Travel、备份或平台保留记录**；具体平台保留策略以 Cloudflare 为准。

5、每个 IP 每 15 分钟最多创建 12 个会话。服务器只记录短期随机盐处理的 IP 散列，原始 IP 不保存到本项目数据库。Cloudflare 平台本身的访问与安全日志受账户配置和平台策略控制，本项目默认关闭 Worker Observability。

6、IMEI 是可选回传字段。双卡机型可能有多个 IMEI，本项目展示此次系统返回的字段或你手工补录的一项，不能据此证明已枚举整台设备的全部蜂窝模块。`VERSION` 也可能是系统构建号，不能保证始终等于“关于本机”的公开版本号。

7、浏览器采集只接受白名单字段、有效会话 Cookie 和明确同意；配对会话仅允许已认领的手机提交。浏览器回传与苹果 CMS 回传互斥，成功后不允许重复上传覆盖本次结果。`browser-reported` 仅表示浏览器提交，不具有苹果 CMS 内容签名校验含义；用户选择系统也不作为系统自动识别结果。

依据：[苹果 Profile Service 示例](https://developer.apple.com/library/archive/documentation/NetworkingInternet/Conceptual/iPhoneOTAConfiguration/ConfigurationProfileExamples/ConfigurationProfileExamples.html)、[描述文件安装说明](https://support.apple.com/zh-cn/102400)、[D1 Time Travel](https://developers.cloudflare.com/d1/reference/time-travel/)。归档示例不构成所有当前系统和机型返回 IMEI 的保证。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、本地预览、网络回退与验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

预览脚本先由锁定依赖构建本地二维码资源，再用 `wrangler d1 migrations apply DB --local` 初始化 `.wrangler` 内的本地存储，启动 `wrangler dev --ip 127.0.0.1 --port 8787`。本地预览不会发布网站；Ctrl+C 停止。手机不能访问这台 Mac 的 `127.0.0.1`，真机采集须用部署后的 HTTPS 地址。本机页面读取已部署的公开站点配置，点击线上配对入口后转到线上页面；此后配对会话与结果保存在远程 D1。

页面进入与刷新始终请求真实 API。超时、失败或解码失败后保留页面并显示“演示数据”；演示中的复制、补录和清空仅影响浏览器本地演示状态。接口恢复后的成功响应自动覆盖为真实数据。演示不会触发假采集，不会把示例编号提交为真实设备结果。此工具以排版和 CSS 构图呈现，无运行时外链图片、字体或占位图片依赖。

服务运行后，可在另一个终端验证本地 HTTP、D1、CMS 回调和会话隔离：

```shell
node ./scripts/verify-local.mjs
```

此联调脚本只接受 `127.0.0.1` / `localhost`；会在本机创建明确的测试会话与临时自签名 CMS 样本，不收集真机硬件编号，不证明 Apple 证书信任或真实手机兼容性。单元测试、构建、线上健康检查与手机真机验收属于不同验证范围。

| 故障 | 处理方式 |
| --- | --- |
| Node/npm 缺失或版本过低 | 从 Node.js 官方安装 22.13+ 后重试，建议 24 LTS；脚本不升级系统工具链。 |
| 已登录浏览器，CLI 仍提示登录 | 完成 Wrangler 官方授权；浏览器登录不会自动产生 CLI 授权。 |
| Cloudflare 账户不匹配 | 核对 `deploy.settings.json` 与当前授权账户，脚本不会擅自换账户。 |
| 同名 Worker 没有部署记录 | 核对远端确属本项目，再在交互终端输入 `YES`；自动化模式停止。 |
| 描述文件只下载了，没有结果 | 在系统设置中确认安装，返回原浏览器；会话已过期则重新开始。 |
| 显示“未签名” | 下发描述文件没有站点签名；核对来源与内容后由你决定是否继续，不绕过 HTTPS 告警。 |
| 苹果 UDID 收到但其它字段为空 | 查看逐项原因；IMEI / ICCID 取决于系统回传，IMEI2、型号号码和 SEID 超出现有描述文件可保证的范围，手工补录不能视作自动读取。 |
| Android / 鸿蒙硬件编号没有值 | 属于浏览器权限边界；可回传浏览器基础信息，确需硬件编号时在本机设置核对后补录。 |
| 鸿蒙 3 被识别为 Android 或版本缺失 | 在页面选择鸿蒙；兼容 UA 不提供真实鸿蒙版本，不能使用 Android 兼容版本补值。 |
| 浏览器切到演示模式 | 检查 API 或重新加载；数据恢复后自动显示服务端响应。 |
| 域名绑定存在 DNS / 其它 Worker 冲突 | 脚本停止且不覆盖；核对配置，另选独立子域或由你在控制台处理。 |
| 电脑可访问，手机 4G 的 Safari 未能加载网页 | 先验证手机到域名的网络与 TLS 可达性；尚未进入描述文件授权。代理检查成功不能代替直连与手机验收，不承诺换 Cloudflare IP 或关闭 HTTP/3 即可修复。 |
| 发布完成但健康检查失败 | 检查 `.deploy/deployment.log`、本机网络与 Cloudflare TLS 状态；本次失败不会写成成功，已有成功记录保留，可按同目录待完成记录重试。 |

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、目录和接口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```text
JobsDeviceInfo/
├── 【MacOS】🚀部署到Cloudflare.command  双击部署入口
├── 【MacOS】🌐部署Pages入口.command     更新 Pages 访问入口
├── 【MacOS】🧪本地预览.command          双击本地预览入口
├── README.md                          使用与部署总览
├── .jobs-markdown-toc/                本地动态目录与远端折叠目录过滤器
├── deploy.settings.json               账户与资源名称，无凭据
├── wrangler.json                      Worker、本地 D1 与静态文件模板
├── package.json / package-lock.json    精确版本与锁文件
├── public/                            网页、样式与前端交互
├── src/                               Worker 路由、CMS / plist 与存储
├── pages/                             Pages 薄入口与专用配置
├── data/                              型号映射、来源及MIT许可证
├── migrations/                        D1 结构迁移
├── tests/                             服务端安全与协议单元测试
└── scripts/                           配置生成与本地联调工具
```

目录说明：[网页](./public/README.md)、[服务端](./src/README.md)、[Pages 入口](./pages/README.md)、[部署和联调工具](./scripts/README.md)。`.deploy/`、`.build/`、`.pages-build/`、`.wrangler/`、`node_modules/`、`.deployment.json` 和 `.pages-deployment.json` 是忽略的本地状态，不包含在业务源码统计中。不要把 Cloudflare Token、Cookie、私钥或签名证书加入源码或压缩包。

文档目录：本地保留 `[toc]`；整文件暂存时自动生成按标题层级缩进、默认收起的折叠目录，检出或拉取实际写入文件时还原标签。当前机器已登记本仓精确远端，后续普通克隆首次检出即还原；换机先审阅工具并安装一次。首次接入须整文件暂存清单内全部文档及配套工具，再执行索引检查；安装、验证和撤回见[目录过滤器说明](./.jobs-markdown-toc/README.md)。

| 方法与路径 | 输入 / 输出 |
| --- | --- |
| `GET /api/health` | 服务与会话表健康检查；`ok` 与 `service` 标识。 |
| `POST /api/session` | `{ "consent": true }`；设置 HttpOnly Cookie，返回当前会话与描述文件入口。 |
| `POST /api/pair` | 创建电脑端配对会话，返回一次性随机配对凭据；电脑会话本身不能下载手机描述文件。 |
| `POST /api/pair/claim` | 手机提交 `{ "token": "随机配对凭据", "consent": true }`，一次性加入电脑端会话并取得自己的 Cookie。 |
| `GET /api/session` | 返回自己的会话状态、到期时间与设备字段；无会话为 `session: null`。 |
| `GET /profile.mobileconfig` | 当前 Cookie 对应的 Profile Service 描述文件。 |
| `POST /api/profile/<token>` | 系统CMS签名回传；成功后301返回绝对同源首页，URL不携带设备编号。 |
| `POST /api/session/imei` | `{ "imei": "15位数字" }`；补录当前会话并标记 `manual` 来源。 |
| `POST /api/session/details` | `{ "fields": { "imei2": "…" } }`；九项白名单补录，不能覆盖系统值或修改UDID。 |
| `POST /api/session/browser` | 明确同意后提交系统选择与白名单浏览器数据；仅普通会话或已认领手机可提交，完成后双端可查看。 |
| `DELETE /api/session` | 删除自己的当前会话并清除 Cookie。 |

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">原生 iOS 设备信息页接入</span><!-- jobs-toc:heading-end -->

OC 新旧工程与 Swift UIKit 工程的首页左侧菜单“用户与设备信息”复用上述配对接口，默认服务地址为 [设备采集站](https://jobs-device-info-pages.pages.dev/)，无需增加服务端路由或重新部署。

- 进入页面先显示本地公开设备信息，同时查询当前临时会话；用户点击联网采集并确认后，App 向 `POST /api/pair` 提交 `{}`，使用 `Content-Type: application/json` 和同源 `Origin`。
- App 独立保存本轮内存 Cookie，把返回的 `pairToken` 组成 `/#pair=<token>`，交给外部浏览器。浏览器按网页提示认领会话，在本台 iPhone / iPad 上选择苹果系统确认、下载描述文件并到设置确认；浏览器 Cookie 与 App Cookie 不互相复制。
- 返回 App 后，原会话通过 `GET /api/session` 刷新结果；`session.state` 为 `received` 才表示完成，仍须检查实际 `device.udid`。浏览器基础信息采集也会完成会话，但不能取得 UDID；需要 UDID 时应重新采集并选择苹果系统确认。
- `device.fieldSources` 区分系统回传、资料映射、浏览器和手工补录。`version` 是构建号，`osVersion` 才是系统版本；IMEI、序列号等仅展示实际返回值，缺失时保留说明，不以 IDFV 或样例编号替代。
- 服务端会话固定 15 分钟过期，重新采集会使旧配对失效；过期、断网、超时或响应异常时保留本地公开信息并提供重试。App 结果与 Cookie 不落磁盘、不写日志，离线可直接查看原有本地信息。
- 配对链接只用于本次采集，不转发给其它设备；协议无法证明回传者就是当前 App 所在设备，结果也不用于设备身份认证。模拟器可验证页面与错误状态，真实 UDID 回传须在真机完成系统确认后验收。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">六、工程规模和依赖 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

统计日期：2026-10-29。依据当前 `public/index.html`、`src/index.js`、`migrations/*.sql`、`wrangler.json`、`package.json` 与锁文件；业务规模按路由条目和 HTTP 方法 / 路径组合统计，弹层与静态文件不另计页面，健康检查不计业务接口。

| 项目 | 规模与口径 |
| --- | --- |
| Web 页面 | 首页 1 个，业务子页面 0 个；页面路由 1 个。 |
| 对外业务 HTTP 接口 | 10 个，见上表除 `/api/health` 外的条目；无 RPC / MQ。 |
| 部署单元 | 1 个采集 Worker 与 1 个 Pages 薄入口；数据库和业务仅运行一份。 |
| 核心业务表 | 1 张 `sessions`；`rate_salts`、`rate_limits` 为短期限流辅助表。 |
| 业务状态机 | 1 个会话：直接创建或电脑配对 → 手机加入 → 等待 → 已收到 → 到期 / 删除。 |
| 外部系统 | Cloudflare D1 存储、Apple Profile Service 回调；无支付、短信、地图或第三方分析。 |
| 定时任务 | 1 个 Cron，每 15 分钟清理过期会话及限流记录。 |
| 运行时规模 | 自托管工具，尚未建立峰值 QPS、日增量或容量承诺；以账户实际额度为限。 |
| 建库与提交 | 独立 Git 仓库；首次提交 2026-10-29 10:54:37 +0800（`bb85d4b`），最近提交 2026-10-29 11:11:22 +0800（`f19e429`）；当前 HEAD 历史 3 次提交、1 位贡献者；仓库实际创建时间未独立记录。 |

工具链与依赖版本由 `package.json` 和 `package-lock.json` 固定，锁文件已入库；Node.js 最低 22.13。页面使用浏览器原生能力，无前端框架；iOS / iPadOS、Android 和鸿蒙（含 3）分别走对应网页流程，真机兼容性仍须在目标系统和浏览器验收，不能把 UA 夹具测试当作实机结果。

| 直接依赖 | 锁定版本 | 来源 / 许可证 | 用途 |
| --- | --- | --- | --- |
| [**ASN1js**](https://github.com/PeculiarVentures/ASN1.js) | 4.0.0 | npm 公库 / BSD-3-Clause | 解析 CMS ASN.1。 |
| [**PKIjs**](https://github.com/PeculiarVentures/PKI.js) | 4.0.1 | npm 公库 / BSD-3-Clause | 校验 CMS 内容签名；不代表已校验 Apple 信任链。 |
| [**fast-xml-parser**](https://github.com/NaturalIntelligence/fast-xml-parser) | 5.11.2 | npm 公库 / MIT | 严格处理 plist XML。 |
| Wrangler | 4.154.0 | npm 公库 / MIT OR Apache-2.0 | 本地运行、D1 迁移、部署。 |
| [**node-qrcode**](https://github.com/soldair/node-qrcode) | 1.5.4 | npm 公库 / MIT | 在浏览器本地生成配对二维码，不调用第三方二维码服务。 |
| [**esbuild**](https://esbuild.github.io/) | 0.28.2 | npm 公库 / MIT | 构建随项目打包的二维码模块。 |
| [**jsQR**](https://github.com/cozmo/jsQR) | 1.4.0 | npm 公库 / Apache-2.0 | 独立解码生成的二维码，用于验证内容正确。 |

直接依赖均使用精确版本，传递依赖以锁文件为准；无私有依赖。许可证依据对应安装包的 `package.json`。这里不把“未专门进行全量供应链漏洞审计”表述成“没有漏洞”。

源码统计按文件与物理行计算，包含注释、空行，日期同上。业务代码为 `src/*.js`、`pages/worker.js`、`public/index.html` / `app.js` / `styles.css` / `device-capabilities.js` 与数据库 SQL；测试为 `tests/*.test.mjs` 和 `scripts/verify-local.mjs`；配置与脚本包括根配置、Pages 配置和部署 / 构建工具。排除第三方 `node_modules`、生成的 `public/qr-code.js`、`public/public-site.json`、锁文件、第三方型号映射资料、说明文档、许可证文本、隐藏运行目录和构建产物。下表占比只在三类自有源码间计算，四舍五入可能产生 0.1% 误差。

| 类别 | 文件数 | 物理行 | 行数占比 |
| --- | --- | --- | --- |
| 业务代码 | 13 | 3354 | 55.7% |
| 测试代码 | 5 | 1344 | 22.3% |
| 配置与脚本 | 12 | 1325 | 22.0% |
| 第三方与生成资源 | 排除 | 排除 | 不计入分母 |

```mermaid
pie showData
  title 自有源码物理行数
  "业务代码" : 3354
  "测试代码" : 1344
  "配置与脚本" : 1325
```

功能覆盖：HTTPS、Cookie 会话隔离、同源写入校验、CMS 签名完整性、一次性回调和限流已实现；无证书绑定、JWT、设备身份认证、相机、蓝牙、推送、定位、支付或第三方埋点。数据库迁移由 Wrangler 管理；前端支持系统深浅色与中文界面，网络失败使用显式演示状态。

模块依赖与核心流程保留为可编辑 [**Mermaid**](https://mermaid.js.org) 源码：

```mermaid
flowchart LR
  P[public/index.html + app.js] --> W[src/index.js / Worker]
  W --> R[src/profile.js / CMS 与 plist]
  W --> BR[src/browser-device.js / 浏览器白名单与来源]
  W --> S[src/storage.js / 哈希与到期清理]
  W --> D[(Cloudflare D1)]
  S --> D
  P --> QR[public/qr-code.js / 本地二维码资源]
  C[部署 .command] --> H[scripts/deploy-config.mjs]
  C --> V[Wrangler / Cloudflare]
```

```mermaid
flowchart TD
  A[public/index.html 进入页面] --> B[GET /api/session]
  B --> R{设备入口}
  R -->|电脑| T[POST /api/pair / 显示二维码]
  T --> U[手机扫码 / 同意并加入配对]
  U --> V[POST /api/pair/claim]
  V --> P{手机采集方式}
  R -->|手机直接打开| C{用户同意采集?}
  C -->|否| E[保持说明与空态]
  C -->|是| D[POST /api/session]
  D --> P
  P -->|iPhone / iPad Safari| F[下载 Profile Service 描述文件]
  P -->|Android / 鸿蒙浏览器| BR[POST /api/session/browser]
  BR --> BV{同意 / Cookie / 角色 / 白名单有效?}
  BV -->|否| J[拒绝回传 / 显示可重试状态]
  BV -->|是| K[src/index.js 原子保存会话结果]
  F --> G[手机设置 / 用户确认]
  G --> H[src/index.js 接收 CMS]
  H --> I{签名与一次性 Challenge有效?}
  I -->|否| J
  I -->|是| K
  K --> L[手机网页与配对电脑同步结果]
  L --> M{IMEI 是否回传?}
  M -->|是| N[显示系统值]
  M -->|否| O[提示可选手动补录]
  N --> Q[到期或清除后不可访问]
  O --> Q
```

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">七、日志和配置撤回 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

双击脚本的日志位于系统临时目录，名称分别为 `【MacOS】🚀部署到Cloudflare.log`、`【MacOS】🧪本地预览.log`。运行时显示真实位置；日志为纯文本，过滤认证令牌、颜色和回调令牌。`.deploy/` 还保留本项目部署输出、数据库列表和健康检查结果，均不含 Cloudflare OAuth 凭据。

停止本地预览按 Ctrl+C。部署脚本不修改系统代理、Shell 初始化文件或全局 npm 包；单条 curl 使用的显式代理随请求结束停止。配置了独立域名时 Cloudflare 会管理该域名所需的 DNS 与 TLS；解绑在 Cloudflare 控制台精确选择本项目的独立域名，不操作原站点或其它记录。远端服务会继续运行；停止网站可在 Cloudflare 控制台精确选择 `jobs-device-info` Worker，数据库另行按需要处理。删除远端资源属于单独操作，本工具不会自动删除其它资源或执行清库。

## 八、<span id="cloudflare-release-rollback">发布版本恢复</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在支持样式的终端，发布地址以绿色下划线显示，已通过检查的步骤以绿色粗体标记。脱敏日志和供工具解析的回执使用纯文本。

- Worker 的版本恢复以 Cloudflare 当前账户、对应 Worker、当前活动部署、拟恢复版本及其数据库兼容性为依据。仅在确认这些对象和恢复点后操作。精确版本回滚会新建该版本占 100% 流量的发布。[Cloudflare Workers 回滚说明](https://developers.cloudflare.com/workers/versions-and-deployments/rollbacks/)
- Pages 独立恢复对应 Pages 项目的已知生产部署。恢复后核对生产域及 API 健康，并按实际地址复核本地入口记录与快捷方式。[Cloudflare Pages 回滚说明](https://developers.cloudflare.com/pages/configuration/rollbacks/)
- 当前本地发布记录用于核对项目归属、地址和健康结果，缺少发布前的精确流量配置、D1 恢复点及域名绑定快照。历史版本恢复与数据库恢复是不同操作。需要撤回 D1 迁移或 DNS 绑定时，先核对对应服务原点与受影响对象。现有脚本保留这些资源。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
