// Frames the raw captures from capture.sh into store-sized marketing images
// with headless Chrome. No npm dependencies.
// Usage: node tool/store_screenshots/render.mjs
import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const root = resolve(here, '../..');
const chrome = process.env.CHROME ?? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';

const scenes = {
  '1_library': { en: 'All your documents,\none calm place', ko: '모든 문서를\n차분한 한곳에' },
  '2_document': { en: 'Markdown,\nbeautifully rendered', ko: '마크다운을\n보기 좋게' },
  '3_contents': { en: 'Jump anywhere\nwith the outline', ko: '목차로 원하는 곳까지\n바로 이동' },
  '4_code': { en: 'Code with\nsyntax highlighting', ko: '문법 강조된\n코드 블록' },
  '5_search': { en: 'Find any word\nin the document', ko: '문서 속 단어를\n바로 찾기' },
  '6_dark': { en: 'Easy on the eyes,\nday or night', ko: '밤에도 편안한\n다크 모드' },
};
const tagline = { en: 'Markdown, PDF & HTML reader', ko: '마크다운 · PDF · HTML 리더' };

// Store locale folders: deliver (iOS) and supply (Android).
const locales = { en: { ios: 'en-US', android: 'en-US' }, ko: { ios: 'ko', android: 'ko-KR' } };
const devices = {
  iphone: { w: 1320, h: 2868, out: (l, n) => `fastlane/screenshots/ios/${locales[l].ios}/iphone_${n}.png` },
  ipad: { w: 2064, h: 2752, tablet: true, out: (l, n) => `fastlane/screenshots/ios/${locales[l].ios}/ipad_${n}.png` },
  mac: {
    w: 2880, h: 1800, desktop: true,
    out: (l, n) => `fastlane/screenshots/mac/${locales[l].ios}/mac_${n}.png`,
  },
  android: {
    w: 1080, h: 1920,
    out: (l, n) => `fastlane/metadata/android/${locales[l].android}/images/phoneScreenshots/${n}.png`,
  },
};

function shoot(page, params, w, h, out) {
  const url = pathToFileURL(join(here, page)).href + '?' + new URLSearchParams(params);
  const file = join(root, out);
  mkdirSync(dirname(file), { recursive: true });
  execFileSync(chrome, [
    '--headless', '--disable-gpu', '--hide-scrollbars', '--allow-file-access-from-files',
    '--force-device-scale-factor=1', `--window-size=${w},${h}`, `--screenshot=${file}`, url,
  ], { stdio: 'ignore' });
  console.log(out);
}

for (const [device, spec] of Object.entries(devices)) {
  for (const locale of Object.keys(locales)) {
    for (const [scene, title] of Object.entries(scenes)) {
      const raw = join(root, `build/screenshots/raw/${device === 'mac' ? 'macos' : device}/${locale}_${scene}.png`);
      if (!existsSync(raw)) { console.warn(`missing ${raw}`); continue; }
      shoot('frame.html', {
        shot: pathToFileURL(raw).href, title: title[locale], w: spec.w, h: spec.h,
        dark: scene === '6_dark' ? '1' : '0', tablet: spec.tablet ? '1' : '0', desktop: spec.desktop ? '1' : '0',
      }, spec.w, spec.h, spec.out(locale, scene));
    }
  }
}
// Play listing icon: 512x512 PNG from the app icon source (macOS sips).
for (const locale of Object.keys(locales)) {
  const out = `fastlane/metadata/android/${locales[locale].android}/images/icon.png`;
  mkdirSync(dirname(join(root, out)), { recursive: true });
  execFileSync('sips', ['-z', '512', '512', join(root, 'assets/icons/app_icon.png'), '--out', join(root, out)],
    { stdio: 'ignore' });
  console.log(out);
}
for (const locale of Object.keys(locales)) {
  shoot('feature.html', { tagline: tagline[locale] }, 1024, 500,
    `fastlane/metadata/android/${locales[locale].android}/images/featureGraphic.png`);
}
