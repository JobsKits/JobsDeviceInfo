# JobsDeviceInfo Web 前端代码地图

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、从操作定位代码](#jobs-toc-heading-2)
- [二、验证入口](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

[页面入口](../index.html)分别加载业务脚本和三维场景。二维码、本机采集和回传结果都可在三维模块未加载时独立工作。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、从操作定位代码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 操作 | 实现 |
| --- | --- |
| 扫码配对、认领与切换本机 | [app.js](../app.js) 管理配对片段、同意、轮询和状态。二维码从 [qr-entry.mjs](../qr-entry.mjs) 构建。 |
| 识别设备与回传 | [device-capabilities.js](../device-capabilities.js) 读取浏览器可用信息。[Worker](../../../../后端/Worker/README.md) 处理同源请求、回调及会话。 |
| 查看结果、复制、补录与清除 | [app.js](../app.js) 渲染字段、来源与缺值原因，处理剪贴板反馈、焦点恢复和清除重试。 |
| 三维手机与信号轨迹 | [device-model.js](../device-model.js) 的 `createDevice`、`createSignals` 构建机身、屏幕与轨迹。屏幕只按 `data-phase` 切换图案。 |
| 拖动、暂停、复位 | [device-scene.js](../device-scene.js) 处理输入、镜头、可见性和 WebGL 恢复。首次成功绘制前显示[静态示意图](../device-preview.svg)。 |
| 窄屏、深浅色、键盘焦点 | [styles.css](../styles.css) 和 [index.html](../index.html) 维护布局、控件及文字说明。 |

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验证入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

按照[构建说明](../../../../../../工具/README.md)生成页面，再查[回归步骤](../../../../../../测试/README.md)。同意、过期、删除和本地演示的边界见[前端说明](../README.md)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
