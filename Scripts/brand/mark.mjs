// Dictator's mark: a D made of a text cursor and a voice. The stem is the cursor. The bowl is a
// band of silk leaving it, the same threads the app draws while you speak.
//
// Units: the mark is 1 tall, y runs down, and (0, 0) is the middle of the stem's right edge.
// `Dictator/Views/Components/DictatorMark.swift` draws the flat mark with these same numbers.

export const MARK = {
  stem: 0.125,      // cursor width
  gap: 0.05,        // cursor to the bowl's tips
  reach: 0.735,     // tips to the bowl's furthest point
  inset: 0.012,     // the bowl is this much shorter at each end, so its points don't outgrow the stem
  round: 0.78,      // below 1 the bowl is fuller than a half circle
  tip: 0.035,       // thickness the bowl keeps at its tips
  rest: 0.40,       // thickness at the middle, idle
  live: 0.58,       // and while listening: the bowl fills towards the cursor
}
MARK.width = MARK.stem + MARK.gap + MARK.reach

const { sin, cos, max, min, pow, PI } = Math

/** A point on the bowl. `s` runs from its inner edge (0) to its outer edge (1), `t` from the top tip
 *  (-90 degrees) to the bottom one. */
export function bowl(s, t, thickness = MARK.rest) {
  const c = max(0, cos(t))
  const outer = MARK.reach * pow(c, MARK.round)
  const thick = min(outer, MARK.tip + (thickness - MARK.tip) * pow(c, 1.2)) * pow(c, 0.35)
  return [MARK.gap + outer - thick * (1 - s), (0.5 - MARK.inset) * sin(t)]
}

const STEPS = 120
const angles = Array.from({ length: STEPS + 1 }, (_, i) => -PI / 2 + (PI * i) / STEPS)
const f = (v) => +v.toFixed(3)
export const path = (points, close) => 'M' + points.map(([x, y]) => `${f(x)} ${f(y)}`).join('L') + (close ? 'Z' : '')

/** Places the mark: `h` tall, centred on (cx, cy). */
export function placed(cx, cy, h) {
  const left = cx - (MARK.width * h) / 2 + MARK.stem * h
  const at = ([x, y]) => [left + x * h, cy + y * h]
  return {
    stem: { x: f(left - MARK.stem * h), y: f(cy - h / 2), w: f(MARK.stem * h), h: f(h), r: f((MARK.stem * h) / 2) },
    bowl: (thickness) => path([...angles.map((t) => at(bowl(1, t, thickness))),
                               ...angles.map((t) => at(bowl(0, t, thickness))).reverse()], true),
    /** One thread; `across(t)` says where between the edges it runs. */
    thread: (across) => path(angles.map((t) => at(bowl(across(t), t)))),
  }
}

export const stemRect = (s, fill) => `<rect x="${s.x}" y="${s.y}" width="${s.w}" height="${s.h}" rx="${s.r}" fill="${fill}"/>`

/** The whole mark in one colour. */
export function flat({ cx, cy, h, fill, bowlFill = fill, live = false }) {
  const m = placed(cx, cy, h)
  return `${stemRect(m.stem, fill)}<path d="${m.bowl(live ? MARK.live : MARK.rest)}" fill="${bowlFill}"/>`
}

/** The mark in silk, for a dark ground. `id` keeps its gradients apart from others on the page. */
export function silk({ cx, cy, h, id = 'm', threads = 46, glow = 1 }) {
  const m = placed(cx, cy, h)
  const sheet = (roll, phase, color, opacity, width) => Array.from({ length: threads }, (_, i) => {
    const a = (PI * i) / (threads - 1)
    return `<path d="${m.thread((t) => 0.5 - 0.5 * cos(a) * cos(t * roll + phase))}" fill="none" stroke="${color}" stroke-opacity="${opacity}" stroke-width="${f(width * h)}"/>`
  }).join('')
  return `<defs>
<linearGradient id="${id}-cream" x2="0" y2="1"><stop stop-color="#FFFFFF"/><stop offset="1" stop-color="#D3E1D9"/></linearGradient>
<linearGradient id="${id}-bowl" x1=".1" y1="0" x2=".75" y2="1"><stop stop-color="#A9DEC5"/><stop offset=".45" stop-color="#6BA98E"/><stop offset="1" stop-color="#376550"/></linearGradient>
<filter id="${id}-glow" x="-80%" y="-60%" width="260%" height="220%"><feGaussianBlur stdDeviation="${f(h * 0.08)}"/></filter>
<filter id="${id}-drop" x="-150%" y="-20%" width="400%" height="150%"><feGaussianBlur stdDeviation="${f(h * 0.018)}"/></filter>
<clipPath id="${id}-clip"><path d="${m.bowl()}"/></clipPath></defs>
<path d="${m.bowl()}" fill="#7FB39C" opacity="${0.5 * glow}" filter="url(#${id}-glow)"/>
<path d="${m.bowl()}" fill="url(#${id}-bowl)"/>
<g clip-path="url(#${id}-clip)">${sheet(1.1, 0.2, '#EDFCF4', 0.55, 0.005)}${sheet(-0.9, 2.2, '#C4EBD8', 0.42, 0.0042)}</g>
<g opacity=".45" transform="translate(0 ${f(h * 0.022)})" filter="url(#${id}-drop)">${stemRect(m.stem, '#000')}</g>
${stemRect(m.stem, `url(#${id}-cream)`)}`
}

/** macOS's rounded square, corners continuous. */
export function squircle(x, y, side, r) {
  const n = [[1.528665, 0], [1.08849296, 0], [0.86840694, 0], [0.63149379, 0.07491139], [0.37282383, 0.16905956],
             [0.16905956, 0.37282383], [0.07491139, 0.63149379], [0, 0.86840694], [0, 1.08849296], [0, 1.528665]]
  const turn = [([a, b]) => [side - a * r, b * r], ([a, b]) => [side - b * r, side - a * r],
                ([a, b]) => [a * r, side - b * r], ([a, b]) => [b * r, a * r]]
  let d = ''
  for (const to of turn) {
    const p = n.map(to).map(([a, b]) => `${f(x + a)} ${f(y + b)}`)
    d += `${d ? 'L' : 'M'}${p[0]}C${p[1]} ${p[2]} ${p[3]}C${p[4]} ${p[5]} ${p[6]}C${p[7]} ${p[8]} ${p[9]}`
  }
  return d + 'Z'
}

/** The app icon on a 1024 canvas. `detail`: 'full', or 'small' for 64 px and under, where threads
 *  would only blur: a larger, flatter, brighter mark. */
export function appIcon(detail = 'full') {
  const small = detail === 'small'
  const body = squircle(100, 100, 824, 186)
  const mark = small
    ? `<linearGradient id="s-bowl" x1=".1" y1="0" x2=".7" y2="1"><stop stop-color="#B9EAD3"/><stop offset="1" stop-color="#6BAA8E"/></linearGradient>${flat({ cx: 512, cy: 512, h: 560, fill: '#FBFDFB', bowlFill: 'url(#s-bowl)' })}`
    : silk({ cx: 508, cy: 512, h: 500, id: 'i' })
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024"><defs>
<radialGradient id="ground" cx=".64" cy=".46" r=".84"><stop stop-color="#3B5E4B"/><stop offset=".45" stop-color="#1F3028"/><stop offset="1" stop-color="#101613"/></radialGradient>
<linearGradient id="lip" x2="0" y2="1"><stop stop-color="#fff" stop-opacity=".42"/><stop offset=".35" stop-color="#fff" stop-opacity=".07"/><stop offset="1" stop-color="#fff" stop-opacity=".10"/></linearGradient>
<filter id="shadow" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="13"/></filter></defs>
<path d="${body}" transform="translate(0 12)" opacity=".34" filter="url(#shadow)"/>
<path d="${body}" fill="url(#ground)"/>
<path d="${squircle(103, 103, 818, 184)}" fill="none" stroke="url(#lip)" stroke-width="${small ? 10 : 6}"/>
${mark}</svg>`
}
