# JobsDeviceInfo 本地测试

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、命令与范围](#jobs-toc-heading-2)
- [二、页面复验](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

在项目根按[构建说明](../工具/README.md)准备依赖。这里的测试使用模拟输入与本地数据库，无需登录或发布。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、命令与范围 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 命令 | 检查内容 |
| --- | --- |
| `npm test` | [前端](./前端/)的二维码解码与系统识别、[后端](./后端/)的同意、回传与权限、[部署](./部署/build.test.mjs)的目录迁移、构建清单和配置引用 |
| `npm run build` | Worker 试打包和静态资源生成 |
| `npm run build:pages` | 相同网页及 Pages 转发脚本与全路径路由 |
| `npm run db:local` | 对本地 D1 应用[迁移](../代码/项目代码/后端/Worker/迁移/) |
| `npm run dev` | 在 `127.0.0.1:8787` 启动 Worker，按 Ctrl+C 停止 |
| `npm run verify:local` | 启动服务后在另一终端运行[联调脚本](./联调/verify-local.mjs)，验证苹果模拟 CMS、浏览器数据、双端权限、清除及异常分支 |

联调依赖 [**OpenSSL**](https://openssl-library.org/) 生成临时测试证书，会写本地测试会话。自定义端口可用 `npm run verify:local -- http://127.0.0.1:18787`。脚本只接受回环地址。同一数据库短时间内反复建会话会遇到限流，等下一时段再测。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、页面复验 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1. 在本地页用鼠标或触屏横向拖动手机，检查正反面、暂停和复位。聚焦后使用左右方向键与 Home，开启系统减少动态效果并核对手动旋转。
2. 选择“采集本机信息”，更改系统时检查同意项重置。提交后核对来源、缺值说明、复制对话框和补录。断网清除再恢复，确认旧信息不重现。禁用 WebGL 后重复采集与清除。
3. 双端验证需使用同一可访问站点。手机先完成一次采集，再扫另一台电脑生成的新码，认领前应看不到旧结果或旧操作。同意后核对两端结果和清除同步。
4. 本地预览的生成二维码按钮会转到配置的公开站点。要验证新版配对流程，须让测试浏览器访问同一版服务。真机另核对苹果系统确认、Android 与鸿蒙浏览器实际开放字段。

[本次验证记录](../项目相关报告/资产盘点/README.md) · [部署与预览](../部署/README.md)

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
