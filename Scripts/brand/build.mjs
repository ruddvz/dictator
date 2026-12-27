// Builds every Dictator brand asset from `mark.mjs`: the app icon, the menu bar glyphs, the logo
// files, the README banner and the disk image background. The results are committed, so building
// the app never needs this. Run it only after changing the mark:
//
//   npm install --no-save playwright && npx playwright install chromium
//   node Scripts/brand/build.mjs

import { createRequire } from 'node:module'
import { fileURLToPath } from 'node:url'
import fs from 'node:fs'
import path from 'node:path'
import { MARK, appIcon, flat, placed, silk } from './mark.mjs'

const { chromium } = createRequire(import.meta.url)('playwright')
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..')
const outlines = JSON.parse(fs.readFileSync(path.join(root, 'Scripts/brand/outlines.json'), 'utf8'))
const out = (file, data) => {
  const to = path.join(root, file)
  fs.mkdirSync(path.dirname(to), { recursive: true })
  fs.writeFileSync(to, data)
}
const svg = (w, h, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}">${body}</svg>\n`

/** A line of type from `outlines.json`, its baseline starting at (x, y). */
const type = (name, x, y, size, fill) => `<path transform="translate(${x} ${y}) scale(${size})" fill="${fill}" d="${outlines[name].d}"/>`

// The threads of Home's stage, as in SilkPattern.swift.
const home = [
  { rgb: '143,167,180', stops: [[0, 0], [.42, 0], [.62, .16], [.8, .26], [1, .12]], centre: .42, sway: .16, swayTurns: .55, swayPhase: 2.4, spread: .42, foldTurns: .62, foldPhase: .6, twist: .9, width: .7 },
  { rgb: '127,179,156', stops: [[0, 0], [.44, 0], [.62, .34], [.8, .55], [1, .18]], centre: .46, sway: .13, swayTurns: .7, swayPhase: 3.4, spread: .30, foldTurns: .85, foldPhase: 2.5, twist: .7, width: .8 },
  { rgb: '214,236,224', stops: [[0, 0], [.5, 0], [.78, .75], [1, .06]], centre: .46, sway: .10, swayTurns: .7, swayPhase: 3.5, spread: .10, foldTurns: 1, foldPhase: 2.6, twist: .5, width: .7 },
]
const page = [
  { rgb: '69,111,92', stops: [[0, 0], [.3, .02], [.75, .30], [1, .22]], centre: .28, sway: .14, swayTurns: .7, swayPhase: 3, spread: .34, foldTurns: .8, foldPhase: 2.2, twist: .8, width: .8 },
]
function threads(bands, count, w, h, weight = 1) {
  return bands.map((b, n) => {
    const lines = Array.from({ length: count }, (_, i) => {
      const u = -1 + (2 * i) / (count - 1)
      const points = Array.from({ length: 161 }, (_, s) => {
        const x = s / 160, t = x * 2 * Math.PI
        const y = b.centre + b.sway * Math.sin(t * b.swayTurns + b.swayPhase) + u * b.spread * Math.cos(t * b.foldTurns + b.foldPhase + u * b.twist)
        return `${(x * w).toFixed(1)} ${(y * h).toFixed(1)}`
      })
      return `<path d="M${points.join('L')}" stroke-opacity="${(1 - Math.abs(u) ** 3 * .75).toFixed(3)}"/>`
    }).join('')
    const stops = b.stops.map(([x, a]) => `<stop offset="${x}" stop-color="rgb(${b.rgb})" stop-opacity="${a}"/>`).join('')
    return `<linearGradient id="t${n}" gradientUnits="userSpaceOnUse" x1="0" x2="${w}" y1="0" y2="0">${stops}</linearGradient><g fill="none" stroke="url(#t${n})" stroke-width="${b.width * weight}">${lines}</g>`
  }).join('')
}
const stage = `<radialGradient id="stage" cx=".82" cy=".45" r=".95"><stop stop-color="#2C4338"/><stop offset=".42" stop-color="#1B2722"/><stop offset="1" stop-color="#121916"/></radialGradient>`

/** Mark and wordmark side by side; the type's capital stands as tall as the mark. */
function lockup(x, y, h, ink, bowl, art) {
  const width = MARK.width * h, word = outlines.wordmark, size = (h * 0.8) / word.capHeight
  const mark = art ? silk({ cx: x + width / 2, cy: y + h / 2, h, id: 'k' }) : flat({ cx: x + width / 2, cy: y + h / 2, h, fill: ink, bowlFill: bowl })
  const wordX = x + width + h * 0.34
  return { body: mark + type('wordmark', wordX, y + h * 0.9, size, ink), width: wordX + word.width * size - x }
}

/** The logo on the stage, the silk starting where the wordmark ends. */
const banner = (w, h, radius = 0) => {
  const mark = w * 0.094, left = w * 0.07, top = h * 0.5 - mark * 0.88
  return svg(w, h, `<defs>${stage}<clipPath id="edge"><rect width="${w}" height="${h}" rx="${radius}"/></clipPath></defs>
<g clip-path="url(#edge)"><rect width="${w}" height="${h}" fill="url(#stage)"/><g transform="translate(${w * 0.32} 0)">${threads(home, 84, w * 0.68, h, w / 1000)}</g></g>
${lockup(left, top, mark, '#F1F4F2', null, true).body}
${type('tagline', left, top + mark * 1.8, mark * 0.34, '#B2BFB8')}`)
}

/** The disk image window: Dictator on the left, Applications on the right (make-dmg.sh places them). */
const disk = svg(660, 480, `<defs><linearGradient id="paper" x2="0" y2="1"><stop stop-color="#FBFCFB"/><stop offset="1" stop-color="#E6ECE8"/></linearGradient>
<linearGradient id="go" gradientUnits="userSpaceOnUse" x1="252" x2="408" y1="0" y2="0"><stop stop-color="#456F5C" stop-opacity="0"/><stop offset=".35" stop-color="#456F5C" stop-opacity=".55"/><stop offset="1" stop-color="#456F5C"/></linearGradient></defs>
<rect width="660" height="480" fill="url(#paper)"/><g transform="translate(0 -96)">${threads(page, 50, 660, 250)}</g>
${type('dmgTitle', 330 - outlines.dmgTitle.width * 13, 92, 26, '#1E2321')}
<g fill="none" stroke="url(#go)" stroke-width="1.1">${Array.from({ length: 15 }, (_, i) => {
  const u = (i - 7) / 7
  return `<path d="M252 ${206 + u * 16}C300 ${206 + u * 26} 338 ${206 - u * 20} 404 206"/>`
}).join('')}</g><path d="M395 197L405 206L395 215" fill="none" stroke="#456F5C" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"/>
${type('dmgNote', 330 - outlines.dmgNote.width * 6.5, 314, 13, '#525B56')}`)

// The glyphs are one-colour vector PDFs on an 18 pt square, written by hand: a path and a fill.
function glyph(live) {
  const m = placed(9, 9, 14.5), n = (v) => +v.toFixed(3), up = (y) => n(18 - y)
  const { x, y, w, h, r } = m.stem, k = r * 0.5523
  const stem = `${n(x)} ${up(y + r)} m ${n(x)} ${up(y + r - k)} ${n(x + r - k)} ${up(y)} ${n(x + r)} ${up(y)} c ${n(x + r + k)} ${up(y)} ${n(x + w)} ${up(y + r - k)} ${n(x + w)} ${up(y + r)} c
${n(x + w)} ${up(y + h - r)} l ${n(x + w)} ${up(y + h - r + k)} ${n(x + r + k)} ${up(y + h)} ${n(x + r)} ${up(y + h)} c ${n(x + r - k)} ${up(y + h)} ${n(x)} ${up(y + h - r + k)} ${n(x)} ${up(y + h - r)} c h f`
  const points = m.bowl(live ? MARK.live : MARK.rest).slice(1, -1).split('L').map((p) => p.split(' ').map(Number))
  const bowl = points.map(([px, py], i) => `${n(px)} ${up(py)} ${i ? 'l' : 'm'}`).join('\n') + ' h f'
  const content = `0 g\n${stem}\n${bowl}\n`
  const objects = ['<< /Type /Catalog /Pages 2 0 R >>', '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
                   '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 18 18] /Resources << >> /Contents 4 0 R >>',
                   `<< /Length ${content.length} >>\nstream\n${content}endstream`]
  let pdf = '%PDF-1.4\n'
  const offsets = objects.map((body, i) => { const at = pdf.length; pdf += `${i + 1} 0 obj\n${body}\nendobj\n`; return at })
  const start = pdf.length
  return pdf + `xref\n0 5\n0000000000 65535 f \n${offsets.map((o) => `${String(o).padStart(10, '0')} 00000 n \n`).join('')}trailer\n<< /Size 5 /Root 1 0 R >>\nstartxref\n${start}\n%%EOF\n`
}
const assets = 'Dictator/Assets.xcassets'
out(`${assets}/DictatorMenuBar.imageset/DictatorMenuBar.pdf`, glyph(false))
out(`${assets}/DictatorMenuBarLive.imageset/DictatorMenuBarLive.pdf`, glyph(true))

const box = (h, pad) => [MARK.width * h + pad * 2, h + pad * 2]
for (const [name, ink, bowl] of [['light', '#1E2321', '#456F5C'], ['dark', '#F1F4F2', '#7FB39C']]) {
  const [w, h] = box(400, 40).map(Math.round)
  out(`docs/assets/brand/mark-on-${name}.svg`, svg(w, h, flat({ cx: w / 2, cy: h / 2, h: 400, fill: ink, bowlFill: bowl })))
  const l = lockup(20, 20, 200, ink, bowl)
  out(`docs/assets/brand/logo-on-${name}.svg`, svg(Math.ceil(l.width + 40), 240, l.body))
}

const browser = await chromium.launch()
async function png(file, source, w, h, scale = 1) {
  const view = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale })
  await view.setContent(`<style>*{margin:0}svg{display:block;width:${w}px;height:${h}px}</style>${source}`)
  out(file, await view.screenshot({ omitBackground: true }))
  await view.close()
}
for (const [points, scale] of [16, 32, 128, 256, 512].flatMap((p) => [[p, 1], [p, 2]])) {
  const side = points * scale
  await png(`${assets}/AppIcon.appiconset/icon_${points}x${points}${scale === 2 ? '@2x' : ''}.png`, appIcon(side <= 64 ? 'small' : 'full'), side, side)
}
await png('docs/assets/brand/icon.png', appIcon(), 512, 512)
await png('docs/assets/brand/banner.png', banner(1280, 480, 28), 1280, 480)
await png('docs/assets/brand/social-preview.png', banner(1280, 640), 1280, 640)
await png('Scripts/brand/dmg-background.png', disk, 660, 480)
await png('Scripts/brand/dmg-background@2x.png', disk, 660, 480, 2)
await browser.close()
