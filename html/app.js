// The screen of the drone: picture frame, numbers, keys, warnings and the scanner. It never takes the cursor.
const view = document.getElementById('view')
const el = {} // the parts that change
let labels = {}, noise = null

function h(tag, props, ...kids) {
  const node = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') node.className = v
    else if (k.includes('-')) node.setAttribute(k, v)
    else node[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) node.append(kid)
  return node
}

const NS = 'http://www.w3.org/2000/svg'
function svg(box, ...shapes) {
  const root = document.createElementNS(NS, 'svg')
  root.setAttribute('viewBox', box)
  root.setAttribute('aria-hidden', 'true')
  for (const [tag, attrs] of shapes) {
    const s = document.createElementNS(NS, tag)
    for (const [k, v] of Object.entries(attrs)) s.setAttribute(k, v)
    root.append(s)
  }
  return root
}
const ICONS = {
  battery: 'M3 8h15v8H3zM21 11v2', signal: 'M4 19v-3M9 19v-7M14 19v-11M19 19V4', wanted: 'M12 3l10 18H2zM12 10v5M12 18v.01', clear: 'M4 12l6 6L20 6', error: 'M6 6l12 12M18 6L6 18',
}
const icon = (name) => svg('0 0 24 24', ['path', { d: ICONS[name] }])
const t = (key, ...args) => args.reduce((text, a) => text.replace('%s', () => a), labels[key] ?? key)
const clock = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`
const COMPASS = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW']

function stat(id, sign, bar) {
  el[id] = h('b', {}, '-')
  if (bar) el[id + 'Bar'] = h('i')
  el[id + 'Box'] = h('div', { class: 'stat' }, h('span', {}, sign ? icon(sign) : null, t('ui_' + id)), el[id], bar ? h('div', { class: 'bar' }, el[id + 'Bar']) : null)
  return el[id + 'Box']
}
const key = (name, text) => h('span', {}, h('kbd', {}, name), t(text))

function build(d) {
  labels = d.labels
  noise = h('canvas', { id: 'noise', width: 240, height: 135 })
  const cross = svg('0 0 64 64', ['path', { d: 'M32 20v8M32 36v8M20 32h8M36 32h8' }], ...(d.police ? [['circle', { class: 'ring', cx: 32, cy: 32, r: 28 }]] : []))
  el.ring = cross.querySelector('.ring')
  el.heading = h('b')
  el.time = h('span')
  el.mode = h('span', { class: 'muted' })
  el.warn = h('div', { class: 'note warn', role: 'alert', hidden: true })
  el.scan = h('div', { class: 'note scan', hidden: true })
  el.warnKey = el.scanKey = ''
  view.replaceChildren(noise, ...['a', 'b', 'c', 'd'].map((c) => h('i', { class: 'corner ' + c })), h('div', { class: 'aim' }, cross),
    h('div', { class: 'top' }, h('span', { class: 'muted' }, h('i', { class: 'live' }), t('ui_live'), el.time), el.heading, el.mode),
    el.warn, el.scan,
    h('div', { class: 'low' },
      h('div', { class: 'stats' }, stat('battery', 'battery', true), stat('signal', 'signal', true), stat('height'), stat('distance'), stat('speed'), stat('zoom')),
      h('div', { class: 'keys' }, key('W A S D', 'key_move'), key(t('key_space'), 'key_up'), key(t('key_ctrl'), 'key_down'), key(t('key_shift'), 'key_boost'),
        d.zoom && key(t('key_wheel'), 'key_zoom'), d.vision && key('G', 'key_vision'), d.police && key(t('key_mouse'), 'key_scan'), key(t('key_back'), 'key_exit'))))
}

function level(id, value, low) {
  el[id].textContent = value + '%'
  el[id + 'Bar'].style.width = value + '%'
  el[id + 'Box'].classList.toggle('low-value', value <= low)
}

function drawWarnings(d) {
  const lines = []
  if (typeof d.lost === 'number') lines.push(t('warn_range', d.lost))
  if (d.battery <= 15) lines.push(t('warn_battery'))
  if (d.hurt) lines.push(t('warn_hurt'))
  const id = lines.join('|')
  if (id === el.warnKey) return
  el.warnKey = id
  el.warn.replaceChildren(...lines.map((x) => h('div', {}, x)))
  el.warn.hidden = !lines.length
}

function drawScan(s) {
  if (el.ring) el.ring.style.strokeDashoffset = 176 * (1 - (s && s.state === 'busy' ? s.progress : 0) / 100)
  const id = s ? [s.state, s.name, s.reason].join('|') : ''
  if (id === el.scanKey) return
  el.scanKey = id
  el.scan.hidden = !s
  if (!s) return
  el.scan.className = 'note scan ' + s.state
  const head = { busy: 'scan_busy', clear: 'scan_clear', wanted: 'scan_wanted', error: 'scan_error' }[s.state]
  el.scan.replaceChildren(h('div', { class: 'head' }, s.state === 'busy' ? null : icon(s.state), t(head)),
    ...(s.state === 'wanted' ? [h('div', {}, s.name), s.reason ? h('div', { class: 'sub' }, s.reason) : ''] : []))
}

// Interference when the drone gets too far away.
function drawNoise(signal) {
  const strength = Math.max(0, (25 - signal) / 25)
  noise.style.opacity = strength * 0.4
  if (!strength) return
  const g = noise.getContext('2d'), img = g.createImageData(noise.width, noise.height)
  for (let i = 0; i < img.data.length; i += 4) {
    img.data[i] = img.data[i + 1] = img.data[i + 2] = Math.random() * 255
    img.data[i + 3] = 255
  }
  g.putImageData(img, 0, 0)
}

function update(d) {
  level('battery', d.battery, 15)
  level('signal', d.signal, 25)
  el.height.textContent = d.height + ' m'
  el.distance.textContent = d.distance + ' m'
  el.speed.textContent = d.speed + ' km/h'
  el.zoom.textContent = d.zoom + 'x'
  el.heading.textContent = `${COMPASS[Math.round(d.heading / 45) % 8]} ${String(d.heading).padStart(3, '0')}°`
  el.time.textContent = clock(d.seconds)
  el.mode.textContent = t('mode_' + d.mode)
  drawWarnings(d)
  drawScan(d.scan)
  drawNoise(d.signal)
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'show') { build(data); view.hidden = false }
  if (data.action === 'update' && !view.hidden) update(data)
  if (data.action === 'hide') { view.hidden = true; view.replaceChildren() }
})
