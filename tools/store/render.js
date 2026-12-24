// Puts headlines above the pictures of the app, for the App Store and the README.
//
//     node tools/store/render.js <folder with the pictures>        needs Playwright with Chromium and the font Inter
//
// The pictures come from the CI: Actions → CI → Run workflow, with "App Store" switched on. The results have the sizes
// that App Store Connect asks for and end up in docs/app-store. Devices without pictures are left out.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

const PICTURES = path.resolve(process.argv[2] ?? '.');
const ROOT = path.join(__dirname, '../..');
const TARGET = path.join(ROOT, 'docs/app-store');

const LOGO = fileURL(path.join(ROOT, 'MailArchi/Assets.xcassets/Logo.imageset/Logo.png'));

/// The sizes of App Store Connect: 6.9", 13" and both displays of the iPhone Duo. `screen` is the width of the screen in the
/// picture.
const sizes = {
  iphone: { width: 1320, height: 2868, screen: 1000, radius: 140, bezel: 20, margin: 104, top: 150, title: 118, text: 54 },
  ipad: { width: 2752, height: 2064, screen: 2170, radius: 44, bezel: 30, margin: 291, top: 104, title: 112, text: 54 },
  'duo-outer': { width: 1398, height: 2034, screen: 930, radius: 96, bezel: 20, margin: 110, top: 120, title: 104, text: 50 },
  'duo-inner': { width: 2853, height: 2007, screen: 2130, radius: 90, bezel: 26, margin: 361, top: 100, title: 112, text: 54 },
};

const texts = {
  start: { de: ['Alte Mails\nschnell gefunden', 'Dein eigener Mail-Archiver in der Tasche'],
    en: ['Find that\nold mail', 'Your own Mail-Archiver in your pocket'] },
  sentence: { de: ['Schreib einfach,\nwas du suchst', 'Dein iPhone macht daraus Filter'],
    en: ['Just say what\nyou’re looking for', 'Your iPhone turns it into filters'] },
  results: { de: ['Eingrenzen\nmit einem Tipp', 'Absender, Zeitraum, Ordner und Konto'],
    en: ['Narrow it down\nwith a tap', 'Sender, dates, folder and account'] },
  mail: { de: ['Lesen wie\nam ersten Tag', 'Newsletter, Rechnungen und Anhänge'],
    en: ['Read it like\nthe day it came', 'Newsletters, invoices and attachments'] },
  overview: { de: ['Dein Archiv\nin Zahlen', 'Verlauf, häufigste Absender und Konten'],
    en: ['Your archive\nin numbers', 'History, top senders and accounts'] },
  folders: { de: ['Stöbern wie\nim Postfach', 'Alle Konten und Ordner an einem Ort'],
    en: ['Browse it like\nyour mailbox', 'All accounts and folders in one place'] },
  readOnly: { de: ['Liest nur.\nLöscht nichts.', 'Mit Face ID geschützt, ohne Werbung'],
    en: ['Only reads.\nNever deletes.', 'Protected by Face ID, free of ads'] },
  columns: { de: ['Alles nebeneinander', 'Ordner, Liste und Mail auf einen Blick'],
    en: ['Everything side by side', 'Folders, list and mail at a glance'] },
  unfolded: { de: ['Aufklappen, mehr sehen', 'Ordner, Liste und Mail nebeneinander'],
    en: ['Unfold it, see more', 'Folders, list and mail side by side'] },
};

/// Picture, look and text, in the order for the store. Half of them are light, half are dark.
const panels = {
  iphone: [['start', 'light', 'start'], ['sentence', 'dark', 'sentence'], ['results', 'light', 'results'], ['mail', 'dark', 'mail'],
    ['overview', 'light', 'overview'], ['folders', 'dark', 'folders'], ['start', 'both', 'readOnly']],
  ipad: [['mail', 'light', 'columns'], ['overview', 'dark', 'overview'], ['results', 'light', 'results'], ['mail', 'both', 'readOnly']],
  'duo-inner': [['mail', 'light', 'unfolded'], ['overview', 'dark', 'overview'], ['results', 'light', 'results'], ['mail', 'both', 'readOnly']],
  'duo-outer': [['start', 'light', 'start'], ['sentence', 'dark', 'sentence'], ['overview', 'light', 'overview'], ['folders', 'dark', 'folders']],
};

function fileURL(file) {
  return `data:image/png;base64,${fs.readFileSync(file).toString('base64')}`;
}

/// The stamps of senders in the demo, in the colors they have in the app.
const senders = [['HE', '#7d3b70'], ['PE', '#80590f'], ['BA', '#0d6b75'], ['RA', '#2f6b45'], ['PA', '#a8402b']];

function stamp([letters, color], { x, y, size, turn }) {
  const teeth = 9;
  let holes = '';
  for (let i = 0; i <= teeth; i++) {
    const at = (i * 100) / teeth;
    for (const [cx, cy] of [[at, 0], [at, 100], [0, at], [100, at]]) holes += `<circle cx="${cx}" cy="${cy}" r="3.4"/>`;
  }
  const id = `${letters}${Math.round(x)}`;
  return `<svg viewBox="0 0 100 100" style="left: ${x}px; top: ${y}px; width: ${size}px; transform: rotate(${turn}deg)">
    <mask id="${id}"><rect width="100" height="100" fill="#fff"/>${holes}</mask>
    <g mask="url(#${id})"><rect width="100" height="100" fill="#fff"/><rect x="9" y="9" width="82" height="82" fill="${color}"/></g>
    <text x="50" y="62" text-anchor="middle">${letters}</text>
  </svg>`;
}

/// Two circles and waves, like a machine cancels letters.
function postmark({ x, y, size, turn }) {
  const waves = [0, 1, 2, 3, 4].map((i) => `<path d="M106 ${26 + i * 12}q12-9 24 0t24 0 24 0 24 0 24 0 24 0 24 0"/>`).join('');
  return `<svg class="postmark" viewBox="0 0 280 100" style="left: ${x}px; top: ${y}px; width: ${size}px; transform: rotate(${turn}deg)">
    <circle cx="50" cy="50" r="47"/><circle cx="50" cy="50" r="31"/>${waves}</svg>`;
}

const style = `
  * { margin: 0; box-sizing: border-box }
  body { position: relative; overflow: hidden; font-family: 'Inter Display', 'Inter', sans-serif; color: #fff }
  .layer { position: absolute; inset: 0; background: linear-gradient(165deg, #12838f, #075660 70%) }
  .layer.dark { background: linear-gradient(165deg, #21363a, #0b1415 70%) }
  /* Both looks in one panel: the dark one covers the right half, cut at a slant. */
  body.both .layer.dark { clip-path: polygon(64% 0, 100% 0, 100% 100%, 36% 100%) }
  h1 { font-weight: 700; line-height: 1.08; letter-spacing: -0.022em; white-space: pre-line }
  p { font-family: 'Inter', sans-serif; line-height: 1.35; color: rgb(255 255 255 / 0.82) }
  svg { position: absolute; overflow: visible; filter: drop-shadow(0 10px 22px rgb(0 0 0 / 0.28)) }
  svg text { font: 700 36px 'Inter', sans-serif; fill: #fff; letter-spacing: 0.02em }
  svg.postmark { fill: none; stroke: #fff; stroke-width: 2; opacity: 0.17; filter: none }
  .device { position: absolute; background: #0b0d0e; box-shadow: 0 0 0 3px #4c585b, 0 50px 110px rgb(0 0 0 / 0.42) }
  /* sips turns the pictures of the iPad, but leaves a note that they still have to be turned. */
  .device img { display: block; width: 100%; image-orientation: none }`;

function device(picture, { screen, radius, bezel }, place) {
  return `<div class="device" style="width: ${screen + 2 * bezel}px; padding: ${bezel}px; border-radius: ${radius + bezel}px; ${place}">
    <img src="${fileURL(picture)}" style="border-radius: ${radius}px"></div>`;
}

/// One look of a panel: everything but the text.
function layer(kind, number, picture, language, look, below) {
  const size = sizes[kind];
  const pick = (i) => senders[(number * 2 + i) % senders.length];
  // One in the corner, like on a letter. The others look out from behind the device, in other places on every panel.
  const isLeft = number % 2 === 1;
  const edge = (size.width - size.screen) / 2;
  const [w, h, s] = [size.width, size.height, size.width > size.height ? 330 : 300];
  const stamps = [
    stamp(pick(0), { x: w - s * (isLeft ? 0.78 : 0.86), y: s * (isLeft ? -0.12 : -0.2), size: s, turn: isLeft ? 13 : -9 }),
    stamp(pick(1), { x: isLeft ? edge - s * 0.78 : edge - s * 0.86, y: h * (isLeft ? 0.62 : 0.46), size: s, turn: isLeft ? -12 : 10 }),
    stamp(pick(2), { x: w - edge - s * (isLeft ? 0.18 : 0.12), y: h * (isLeft ? 0.78 : 0.7), size: s, turn: isLeft ? 9 : -14 }),
  ].join('');
  return `<div class="layer ${look}">
    ${postmark({ x: w * 0.42, y: size.top - 90, size: w * 0.72, turn: -8 })}${stamps}
    ${device(path.join(PICTURES, `${kind}-${language}-${look}-${picture}.png`), size, `left: ${edge - size.bezel}px; top: ${below + 64}px`)}
  </div>`;
}

function panel(kind, number, [picture, look, text], language) {
  const size = sizes[kind];
  const isWide = size.width > size.height;
  const [title, line] = texts[text][language];
  const lines = isWide ? 1 : title.split('\n').length;
  const below = size.top + lines * size.title * 1.08 + size.text * 1.35 + 24;
  const looks = look === 'both' ? ['light', 'dark'] : [look];
  return `<body class="${look}" style="width: ${size.width}px; height: ${size.height}px">
    ${looks.map((l) => layer(kind, number, picture, language, l, below)).join('')}
    <div style="position: absolute; left: ${size.margin}px; top: ${size.top}px">
      <h1 style="font-size: ${size.title}px">${isWide ? title.replace('\n', ' ') : title}</h1>
      <p style="font-size: ${size.text}px; margin-top: 24px">${line}</p>
    </div>
  </body>`;
}

/// The top of the README.
function header() {
  const phone = { screen: 372, radius: 52, bezel: 9 };
  const place = [[930, 40, -12], [1500, 600, 13], [860, 480, 8], [1590, 70, 11], [1650, 390, -10]];
  return `<body style="width: 1800px; height: 772px"><div class="layer">
    ${postmark({ x: 620, y: -40, size: 900, turn: -8 })}
    ${place.map(([x, y, turn], i) => stamp(senders[i], { x, y, size: 210, turn })).join('')}
    <div style="position: absolute; left: 110px; top: 150px; width: 760px">
      <img src="${LOGO}" style="width: 116px; border-radius: 26px; box-shadow: 0 10px 30px rgb(0 0 0 / 0.3)">
      <h1 style="font-size: 92px; margin-top: 40px">Find that\nold mail</h1>
      <p style="font-size: 34px; margin-top: 26px">Your own Mail-Archiver,<br>on iPhone and iPad.</p>
    </div>
    ${device(path.join(PICTURES, 'iphone-en-light-start.png'), phone, 'left: 1180px; top: 84px')}</div>
  </body>`;
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  async function save(html, { width, height }, file) {
    await page.setViewportSize({ width, height });
    await page.setContent(`<!DOCTYPE html><style>${style}</style>${html}`);
    await page.evaluate(() => document.fonts.ready);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    await page.screenshot({ path: file, type: 'jpeg', quality: 88 });
    console.log(path.relative(ROOT, file));
  }
  const names = fs.readdirSync(PICTURES);
  for (const [kind, list] of Object.entries(panels)) {
    if (!names.some((name) => name.startsWith(`${kind}-`))) {
      console.log(`No pictures of ${kind}`);
      continue;
    }
    for (const language of ['de', 'en']) {
      for (const [i, item] of list.entries()) {
        await save(panel(kind, i, item, language), sizes[kind], path.join(TARGET, language, `${kind}-${i + 1}-${item[2]}.jpg`));
      }
    }
  }
  if (names.includes('iphone-en-light-start.png')) await save(header(), { width: 1800, height: 772 }, path.join(TARGET, 'header.jpg'));
  await browser.close();
})();
