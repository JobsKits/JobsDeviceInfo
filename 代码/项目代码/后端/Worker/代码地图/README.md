# JobsDeviceInfo Worker 代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从请求定位源码](#jobs-toc-heading-2)
- [二、调用边界与回归](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[**Cloudflare Workers**](https://developers.cloudflare.com/workers/) 以 [**JavaScript**](https://developer.mozilla.org/zh-CN/docs/Web/JavaScript) 实现。[服务端说明](../README.md)列出请求体、字段来源、有效期和校验边界。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、从请求定位源码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 入口 | 职责与调用位置 |
| --- | --- |
| [index.js](../index.js) | `fetch` 经 `route` 分发请求。`createSession`、`createPair`、`claimPair` 分别处理单机、电脑发起和手机认领。`sessionResult` 返回当前角色能看到的状态。静态文件交给 `ASSETS`。 |
| [profile.js](../profile.js) | `sendProfile` 调用 `buildProfile`。`receiveProfile` 校验签名、Challenge 与设备字段，失败时只保留受限诊断。 |
| [browser-device.js](../browser-device.js) | `receiveBrowser` 调用 `validateBrowserDevice`，校验系统选项和浏览器数据，区分浏览器报告与手工选择。 |
| [型号和版本资料](../资料/README.md) | `sessionDevice` 合并系统、浏览器、手工和映射结果，未知型号或版本不猜测。 |
| [storage.js](../storage.js) | `sha256` 处理凭据散列。接口访问和 `scheduled` 定时入口调用 `cleanup` 清理过期记录。 |
| [迁移目录](../迁移/) | `0001` 建立会话与限流表，`0002` 增加配对，`0003` 保存回调诊断，`0004` 保存手工补录。 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、调用边界与回归 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[部署配置](../../../../../部署/Cloudflare/代码地图/README.md)绑定 `DB`、网页资源及定时任务。[前端](../../../前端/Web/JavaScript/README.md)调用同源 API，Pages 只转发。运行项目根的 `npm test` 检查[后端用例](../../../../../测试/后端/)，启动本地服务后运行 `npm run verify:local` 检查[回环联调](../../../../../测试/联调/verify-local.mjs)。实际设备的系统确认和手机网络需分别验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
