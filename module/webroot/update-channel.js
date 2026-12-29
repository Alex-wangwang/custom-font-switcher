/* Main-module updates for the personal fork. Plugin channels stay independent. */
(function (root) {
  "use strict";
  const repo = "Alex-wangwang/custom-font-switcher";
  const urls = Object.freeze([
    `https://github.com/${repo}/releases/latest/download/manager-update.json`,
    `https://raw.githubusercontent.com/${repo}/main/update.json`,
    `https://cdn.jsdelivr.net/gh/${repo}@main/update.json`,
  ]);
  function isValidManifest(value) {
    if (!value || !Number.isSafeInteger(value.versionCode) || value.versionCode <= 0) return false;
    const version = value.version;
    if (typeof version !== "string" || !/^v[0-9][A-Za-z0-9._-]*$/.test(version)) return false;
    if (value.zipUrl !== `https://github.com/${repo}/releases/download/${version}/custom-font-switcher-${version}.zip`) return false;
    return typeof value.sha256 === "string" && /^[a-f0-9]{64}$/i.test(value.sha256);
  }
  const channel = Object.freeze({ repo, urls, isValidManifest });
  root.CFSModuleUpdates = channel;
  if (typeof module !== "undefined" && module.exports) module.exports = channel;
})(globalThis);
