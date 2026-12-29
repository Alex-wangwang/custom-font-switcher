/* Main-module updates for the personal fork. Plugin channels stay independent. */
(function (root) {
  "use strict";
  const repo = "Alex-wangwang/custom-font-switcher";
  const urls = Object.freeze([
    "https://api.github.com/repos/" + repo + "/releases/latest",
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
  function parseManifest(value) {
    if (isValidManifest(value)) return value;
    if (!value || value.draft || value.prerelease || !Array.isArray(value.assets)) return null;
    // Releases API responses avoid cross-origin asset redirects in the WebUI.
    const match = String(value.body || "").match(/<!-- cfs-module-update\s*([\s\S]*?)\s*-->/);
    if (!match) return null;
    try {
      const manifest = JSON.parse(match[1]);
      if (!isValidManifest(manifest) || manifest.version !== value.tag_name) return null;
      const asset = value.assets.find(item => item.browser_download_url === manifest.zipUrl);
      if (!asset || asset.size !== manifest.size || asset.digest !== "sha256:" + manifest.sha256) return null;
      return manifest;
    } catch (_) { return null; }
  }
  const channel = Object.freeze({ repo, urls, isValidManifest, parseManifest });
  root.CFSModuleUpdates = channel;
  if (typeof module !== "undefined" && module.exports) module.exports = channel;
})(globalThis);
