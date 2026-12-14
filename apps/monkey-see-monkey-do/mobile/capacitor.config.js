// Capacitor reads this file before capacitor.config.json. It keeps every
// setting from capacitor.config.json and only decides which plugins go into
// the Android app.
//
// Firebase Crashlytics is left out of the Android app unless crash reports are
// switched on in release/config.json ("firebaseCrashlytics": true). Google
// Play's Families policy counts SDKs that are inside an app for children even
// when they are switched off, so a build without crash reports shouldn't carry
// the SDK at all. Turning crash reports on brings it back on the next
// `npx cap sync android`.
const fs = require('fs');
const path = require('path');

const config = JSON.parse(fs.readFileSync(path.join(__dirname, 'capacitor.config.json'), 'utf8'));
let release = {};
try {
  release = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'release', 'config.json'), 'utf8'));
} catch {
  // no release/config.json: crash reports stay off
}
const pkg = JSON.parse(fs.readFileSync(path.join(__dirname, 'package.json'), 'utf8'));
const NOT_PLUGINS = new Set(['@capacitor/core', '@capacitor/android', '@capacitor/ios', '@capacitor/cli']);
const CRASHLYTICS = '@capacitor-firebase/crashlytics';

const androidPlugins = Object.keys(pkg.dependencies || {})
  .filter((name) => !NOT_PLUGINS.has(name))
  .filter((name) => name !== CRASHLYTICS || release.firebaseCrashlytics === true);

config.android = { ...(config.android || {}), includePlugins: androidPlugins };

module.exports = config;
