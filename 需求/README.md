# JobsDeviceInfo 采集页与工程分层

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录边界](#jobs-toc-heading-2)
- [二、页面表现与采集边界](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本期有两项需求。参照 JobsIM 的目录组织分开管理产品和部署代码，并为原有采集页加入 [**Three.js**](https://threejs.org/) 动效。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、目录边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- [产品代码](../代码/项目代码/README.md)集中维护 Web 页面、Worker 业务、型号资料和数据库迁移。[部署目录](../部署/README.md)单独维护 MacOS 脚本、云端配置、域名与 Pages 入口。
- [工具](../工具/README.md)生成受控网页文件。[测试](../测试/README.md)独立放置前后端、构建及联调用例。根目录保留说明、图标、依赖声明与锁文件，已有部署记录及本机数据沿用原位置。
- 工程改名、带空格或从其他工作目录执行时，入口仍能定位源码和配置。两个上传目录只包含各自允许发布的文件。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、页面表现与采集边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本次采用可旋转的三维手机展示等待和回传状态。用户可通过触摸、鼠标或键盘查看模型。默认轻微漂浮，允许暂停和复位，尊重系统减少动态效果设置。图形能力不可用时显示静态图，保留采集和查询功能。

电脑扫码配对和本机采集共用原有会话接口。手机用户明确同意后才认领配对。新码认领前不展示上次会话的设备字段。三维画面只接收状态，设备数据和配对码不进入模型。沿用 15 分钟会话、字段来源、缺值解释、补录及清除逻辑。

[前端实现](../代码/项目代码/前端/Web/JavaScript/README.md) · [本轮验收与待核项](../项目相关报告/资产盘点/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
