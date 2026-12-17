// JobsDeviceInfo · Created by Jobs.
import { fileURLToPath } from 'node:url';
import { buildAssets, readSource, writeBundle } from '../../../工具/build-assets.mjs';

const files = await buildAssets();
files.set('_worker.js', readSource(fileURLToPath(new URL('./worker.js', import.meta.url))));
files.set('_routes.json', `${JSON.stringify({ version: 1, include: ['/*'], exclude: [] }, null, 2)}\n`);
writeBundle('.pages-build', files);
console.log('✔ 已构建 Pages 入口，所有 HTTP 请求由绑定的采集 Worker 处理。');
