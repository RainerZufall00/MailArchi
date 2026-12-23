// Draws the app icon (a stamp under a magnifying glass) and writes it into the asset catalog.
//
//     node tools/icon/render.js        needs Playwright with Chromium
const { chromium } = require('playwright');
const path = require('path');

const ASSETS = path.join(__dirname, '../../MailArchi/Assets.xcassets');

const looks = {
  AppIcon: { top: '#12838f', bottom: '#075660', paper: '#ffffff', line: '#0a6670', ring: '#ffb52e', lens: '#ffffff' },
  AppIconDark: { top: '#1c2b2e', bottom: '#0b1415', paper: '#bfe9ed', line: '#0d3a40', ring: '#ffb52e', lens: '#e3f7f9' },
  AppIconTinted: { top: '#3a3b3f', bottom: '#1c1d20', paper: '#d5d6da', line: '#3a3b3f', ring: '#ffffff', lens: '#f3f3f5' },
};

function stamp(x, y, width, height, paper) {
  const hole = (cx, cy) => `<circle cx="${cx}" cy="${cy}" r="5.2"/>`;
  let holes = '';
  for (let i = 0; i <= 8; i++) holes += hole(x + (i * width) / 8, y) + hole(x + (i * width) / 8, y + height);
  for (let i = 1; i <= 9; i++) holes += hole(x, y + (i * height) / 9.5) + hole(x + width, y + (i * height) / 9.5);
  return `<mask id="perforation"><rect x="${x}" y="${y}" width="${width}" height="${height}" fill="#fff"/><g fill="#000">${holes}</g></mask>
    <rect x="${x}" y="${y}" width="${width}" height="${height}" fill="${paper}" mask="url(#perforation)"/>`;
}

function icon({ top, bottom, paper, line, ring, lens }) {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 220 220" width="1024" height="1024" style="display: block">
    <defs>
      <linearGradient id="background" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${bottom}"/></linearGradient>
      <clipPath id="lens"><circle cx="138" cy="136" r="37"/></clipPath>
    </defs>
    <rect width="220" height="220" fill="url(#background)"/>
    <g transform="rotate(-7 102 98)">
      ${stamp(50, 36, 104, 124, paper)}
      <path d="M66 60h72v60H66zM66 62l36 32 36-32" fill="none" stroke="${line}" stroke-width="6" stroke-linejoin="round"/>
    </g>
    <path d="M166 164l26 26" stroke="${ring}" stroke-width="17" stroke-linecap="round"/>
    <circle cx="138" cy="136" r="37" fill="${lens}"/>
    <g clip-path="url(#lens)"><path d="M90 92l50 50 62-58" fill="none" stroke="${line}" stroke-width="11" stroke-linejoin="round" transform="rotate(-7 138 136)"/></g>
    <circle cx="138" cy="136" r="37" fill="none" stroke="${ring}" stroke-width="10"/>
  </svg>`;
}

(async () => {
  const browser = await chromium.launch();
  const save = async (look, size, file) => {
    const page = await browser.newPage({ viewport: { width: size, height: size } });
    await page.setContent(`<style>body{margin:0} svg{width:100vw;height:100vh}</style>${icon(looks[look])}`);
    await page.screenshot({ path: path.join(ASSETS, file) });
    await page.close();
  };
  for (const look in looks) await save(look, 1024, `AppIcon.appiconset/${look}.png`);
  // The same picture for use inside the app.
  await save('AppIcon', 336, 'Logo.imageset/Logo.png');
  await browser.close();
})();
