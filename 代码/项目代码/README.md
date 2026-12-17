# JobsDeviceInfo 产品代码

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、按任务定位](#jobs-toc-heading-2)
- [二、运行与交付](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

电脑和手机使用同一张采集页面，浏览器只与当前站点通信。独立 [**Cloudflare Worker**](https://developers.cloudflare.com/workers/) 管理配对会话、设备回传和结果查询。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、按任务定位 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 需要处理 | 说明和代码 |
| --- | --- |
| 页面交互、设备识别、三维场景、二维码、结果复制与补录 | [前端说明](./前端/Web/JavaScript/README.md) · [前端地图](./前端/Web/JavaScript/代码地图/README.md) |
| 同意和认领、系统回传、浏览器字段、存储和清理 | [服务端说明](./后端/Worker/README.md) · [后端地图](./后端/Worker/代码地图/README.md) |
| 设备型号与系统版本的推导规则 | [本地资料与许可证](./后端/Worker/资料/README.md) |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、运行与交付 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 修改产品后，在项目根按[构建说明](../../工具/README.md)打包，用[独立测试](../../测试/README.md)核对页面、接口和数据库行为。
- 页面静态资源由 [Worker 配置](../../部署/Cloudflare/wrangler.json)绑定。浏览器只访问构建清单中的公开资源和业务接口。
- [部署目录](../../部署/README.md)维护目标账户、域名、Pages 转发和预览脚本。项目根保留[依赖声明](../../package.json)和[版本锁](../../package-lock.json)，供构建、测试及部署共用。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
