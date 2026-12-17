// JobsDeviceInfo · Created by Jobs.
import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { test } from 'node:test';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../../', import.meta.url));
const cloudflare = '部署/Cloudflare';
const frontend = '代码/项目代码/前端/Web/JavaScript';

function fixture(t) {
  const dir = fs.mkdtempSync(path.join(tmpdir(), '设备 工程 (副本)-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const file = relative => path.join(dir, relative);
  for (const source of ['工具/build-assets.mjs', 'icon.png', frontend,
    '部署/Cloudflare/Pages', '部署/Cloudflare/deploy-config.mjs', '部署/Cloudflare/wrangler.json']) {
    fs.cpSync(path.join(root, source), file(source), {
      recursive: true, filter: name => !['.wrangler', 'node_modules', '.git'].includes(path.basename(name))
    });
  }
  fs.symlinkSync(path.join(root, 'node_modules'), file('node_modules'), 'junction');
  fs.writeFileSync(file(cloudflare + '/public-site.json'), JSON.stringify({ url: 'https://device.example' }));
  const run = (entry, ...args) => execFileSync(process.execPath, [file(entry), ...args], {
    cwd: tmpdir(), stdio: 'pipe', encoding: 'utf8'
  });
  return { file, run };
}

test('项目改名后，从工程外构建，Worker 与 Pages 共用静态资源且不公开源码和配置', t => {
  const { file, run } = fixture(t);
  const source = file(frontend + '/device-scene.js');
  const original = fs.readFileSync(source);
  run('工具/build-assets.mjs');
  const assets = ['app.js', 'device-capabilities.js', 'device-preview.svg', 'device-scene.js', 'icon.png',
    'index.html', 'public-site.json', 'qr-code.js', 'styles.css', 'vendor-licenses.txt'];
  assert.deepEqual(fs.readdirSync(file('.web-build')).sort(), assets);
  const html = fs.readFileSync(file('.web-build/index.html'), 'utf8');
  assert.match(html, /src="\/device-scene\.js"/);
  assert.match(html, /src="\/device-preview\.svg"/);
  assert.match(fs.readFileSync(file('.web-build/vendor-licenses.txt'), 'utf8'), /three/i);
  assert.doesNotMatch(fs.readFileSync(file('.web-build/device-scene.js'), 'utf8'), /from ["']three["']/);
  run(cloudflare + '/Pages/build-pages.mjs');
  assert.deepEqual(fs.readdirSync(file('.pages-build')).sort(), ['_routes.json', '_worker.js', ...assets]);
  for (const name of assets) {
    assert.deepEqual(fs.readFileSync(file('.web-build/' + name)), fs.readFileSync(file('.pages-build/' + name)));
  }
  assert.deepEqual(fs.readFileSync(source), original);
});

test('构建阻止上传额外文件，拒绝覆盖链接指向的目录外文件', t => {
  const { file, run } = fixture(t);
  fs.mkdirSync(file('.pages-build'));
  fs.writeFileSync(file('.pages-build/local.log'), 'private');
  assert.throws(() => run(cloudflare + '/Pages/build-pages.mjs'), /未知文件/);
  assert.equal(fs.readFileSync(file('.pages-build/local.log'), 'utf8'), 'private');
  const target = file('受保护内容');
  fs.writeFileSync(target, 'initial');
  fs.unlinkSync(file('.web-build/app.js'));
  fs.linkSync(target, file('.web-build/app.js'));
  assert.throws(() => run('工具/build-assets.mjs'), /非独立普通文件/);
  assert.equal(fs.readFileSync(target, 'utf8'), 'initial');
});

test('生成的 Worker 配置与本地模板指向相同产品入口、迁移及网页目录', t => {
  const { file, run } = fixture(t);
  const read = name => JSON.parse(fs.readFileSync(file(name), 'utf8'));
  fs.writeFileSync(file(cloudflare + '/deploy.settings.json'), JSON.stringify({
    account_id: 'a'.repeat(32), worker_name: 'fixture', database_name: 'fixture'
  }));
  run(cloudflare + '/deploy-config.mjs', 'config');
  run(cloudflare + '/deploy-config.mjs', 'upload-config');
  const paths = (base, config) => [config.main, config.assets.directory, config.d1_databases[0].migrations_dir]
    .map(name => path.resolve(file(base), name));
  const expected = ['代码/项目代码/后端/Worker/index.js', '.web-build', '代码/项目代码/后端/Worker/迁移'].map(file);
  assert.deepEqual(paths(cloudflare, read(cloudflare + '/wrangler.json')), expected);
  for (const name of ['wrangler.json', 'worker-upload.json']) {
    assert.deepEqual(paths('.deploy', read('.deploy/' + name)), expected);
  }
});
