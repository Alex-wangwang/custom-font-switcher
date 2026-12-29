const assert = require('node:assert/strict');
const test = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const channel = require('../module/webroot/update-channel.js');

function manifest(overrides = {}) {
  return {
    version: 'v1.6.6.2', versionCode: 160602,
    zipUrl: 'https://github.com/Alex-wangwang/custom-font-switcher/releases/download/v1.6.6.2/custom-font-switcher-v1.6.6.2.zip',
    sha256: 'a'.repeat(64), ...overrides,
  };
}

test('main module queries only the personal fork', () => {
  assert.equal(channel.urls.length, 4);
  for (const url of channel.urls) {
    assert.ok(url.includes('Alex-wangwang/custom-font-switcher'));
    assert.ok(!url.includes('ayss2188'));
  }
});
test('accepts the matching fork release metadata', () => {
  assert.equal(channel.isValidManifest(manifest()), true);
});
test('rejects an upstream package even when the version is higher', () => {
  assert.equal(channel.isValidManifest(manifest({versionCode: 999999,
    zipUrl: manifest().zipUrl.replace('Alex-wangwang', 'ayss2188')})), false);
});
test('rejects misleading URLs and versions', () => {
  for (const zipUrl of [manifest().zipUrl + '?redirect=upstream',
    manifest().zipUrl.replace('github.com/', 'github.com.evil.invalid/'),
    manifest().zipUrl.replace('v1.6.6.2.zip', 'v1.6.6.zip')]) {
    assert.equal(channel.isValidManifest(manifest({zipUrl})), false);
  }
  assert.equal(channel.isValidManifest(manifest({version: '../v1'})), false);
});
test('requires a positive numeric version code and full digest', () => {
  for (const versionCode of [0, -1, '160602', NaN, Infinity]) {
    assert.equal(channel.isValidManifest(manifest({versionCode})), false);
  }
  assert.equal(channel.isValidManifest(manifest({sha256: ''})), false);
});

function updateUI(responses) {
  const html = fs.readFileSync(path.join(__dirname, '../module/webroot/index.html'), 'utf8');
  const start = html.indexOf('async function updCheck(manual) {');
  const end = html.indexOf('/* 主按钮：', start);
  const label = {};
  const calls = [];
  const context = vm.createContext({
    CFSModuleUpdates: channel, UPD_JSON_URLS: channel.urls,
    UPD2: {phase: 'idle', has: true}, UPD2_DONE_KEY: 'done', window: {},
    u2: () => label, u2paint: () => {}, showToast: () => {},
    u2curVer: async () => ({ver: 'v1.6.6.1', code: 160601}),
    withTimeout: promise => promise, localStorage: {getItem: () => null},
    fetch: async url => {
      calls.push(url);
      const value = responses[calls.length - 1];
      return {ok: Boolean(value), json: async () => value};
    },
  });
  vm.runInContext(html.slice(start, end), context);
  return {context, calls, check: () => vm.runInContext('updCheck(true)', context)};
}

function release(value = manifest({size: 123})) {
  return {tag_name: value.version, draft: false, prerelease: false,
    body: '<!-- cfs-module-update\n' + JSON.stringify(value) + '\n-->',
    assets: [{browser_download_url: value.zipUrl, size: value.size, digest: 'sha256:' + value.sha256}]};
}

test('reads a stable release through the browser-friendly API', () => {
  assert.deepEqual(channel.parseManifest(release()), manifest({size: 123}));
  assert.equal(channel.parseManifest({...release(), prerelease: true}), null);
  assert.equal(channel.parseManifest({...release(), draft: true}), null);
});

test('rejects release notes when uploaded asset metadata differs', () => {
  const value = release();
  value.assets[0].digest = 'sha256:' + 'f'.repeat(64);
  assert.equal(channel.parseManifest(value), null);
  assert.equal(channel.parseManifest({...release(), tag_name: 'v1.6.6'}), null);
});

test('active WebUI obtains a release without an asset redirect or main update', async () => {
  const ui = updateUI([release()]);
  await ui.check();
  assert.equal(ui.context.UPD2.newCode, 160602);
  assert.equal(ui.context.UPD2.has, true);
  assert.ok(ui.calls[0].startsWith('https://api.github.com/'));
  assert.equal(ui.calls.length, 1);
});

test('active WebUI rejects upstream metadata and selects a fork fallback', async () => {
  const official = manifest({versionCode: 999999,
    zipUrl: manifest().zipUrl.replace('Alex-wangwang', 'ayss2188')});
  const ui = updateUI([official, manifest()]);
  await ui.check();
  assert.equal(ui.context.UPD2.newCode, 160602);
  assert.equal(ui.context.UPD2.has, true);
  assert.equal(ui.calls.length, 2);
});

test('failed WebUI checks clear stale update availability', async () => {
  const ui = updateUI([null, null, null]);
  await ui.check();
  assert.equal(ui.context.UPD2.has, false);
  assert.equal(ui.context.UPD2.phase, 'error');
});
