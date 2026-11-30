// Browser only (npm run dev): a pretend editor with a few decorations, so the UI can be worked on outside the game.
import type { CatalogItem, EditorState, OpenData, Result } from './types'

const raw: [string, string, string, number, string, boolean][] = [
  ['string', 'lights', 'Light string', 120, 'string', true], ['bulbs', 'lights', 'Big bulb row', 90, 'bulbs', true],
  ['icicles', 'lights', 'Icicle lights', 110, 'icicles', true], ['star_lit', 'lights', 'Light star', 130, 'star_lit', true],
  ['flake_lit', 'lights', 'Light snowflake', 140, 'flake_lit', true], ['antlers', 'antlers', 'Reindeer antlers', 100, 'antlers,antlers_s', false],
  ['antlers_lit', 'antlers', 'Light-up antlers', 180, 'antlers_lit', true], ['hat_santa', 'antlers', 'Santa hat', 60, 'hat_santa', false],
  ['wreath', 'greens', 'Wreath', 80, 'wreath,wreath_gold,wreath_s', false], ['wreath_lit', 'greens', 'Light-up wreath', 150, 'wreath_lit', true],
  ['tree', 'roof', 'Christmas tree', 220, 'tree,tree_s', true], ['sleigh', 'roof', 'Sleigh', 350, 'sleigh', false], ['snowman', 'roof', 'Snowman', 180, 'snowman', false],
  ['cane', 'sweets', 'Candy cane', 15, 'cane,canes', false], ['gingerbread', 'sweets', 'Gingerbread man', 20, 'gingerbread', false],
  ['bauble', 'hang', 'Bauble', 10, 'bauble_red,bauble_gold,bauble_green,bauble_blue,bauble_silver,bauble_pink', false],
  ['bow_big', 'bows', 'Giant bow', 90, 'bow_big_red,bow_big_gold,bow_big_green', false], ['sign', 'snow', 'Sign', 50, 'sign_merry,sign_ho', false],
]

const catalog: CatalogItem[] = raw.map(([id, cat, label, price, keys, light]) => ({
  id, cat, label, price, light, fixed: false, string: id === 'string',
  models: keys.split(',').map((key) => ({ key, label: key.split('_').pop()!.replace(/^./, (c) => c.toUpperCase()) })),
}))

export const mockOpen: OpenData = {
  catalog,
  categories: [['lights', 'Lights'], ['antlers', 'Antlers & hats'], ['greens', 'Wreaths & greens'], ['roof', 'Roof'], ['sweets', 'Sweets'], ['hang', 'Ornaments'], ['bows', 'Bows & gifts'], ['snow', 'Snow & signs']].map(([id, label]) => ({ id, label })),
  palettes: [
    { id: 'm', label: 'Multi', swatch: ['#ff1a14', '#19ff48', '#2a5cff', '#ffa012'] }, { id: 'w', label: 'Warm', swatch: ['#ffd38a'] },
    { id: 'i', label: 'Ice', swatch: ['#a8dcff'] }, { id: 'f', label: 'Festive', swatch: ['#ff1a14', '#19ff48'] },
  ],
  patterns: ['steady', 'alternate', 'twinkle', 'chase', 'flash'].map((id) => ({ id, label: id.replace(/^./, (c) => c.toUpperCase()) })),
  cost: 'item', refund: 50,
  stock: { string: 2, antlers: 1, antlers_lit: 1, wreath: 3, tree: 1, bauble: 12, cane: 4, hat_santa: 0 },
  base: { wreath: 1 },
  presets: [{ id: 1, name: 'Rudolph', count: 9, usable: true }, { id: 2, name: 'Sunday van', count: 14, usable: false }],
  limits: { decorations: 30, strings: 3, length: 8, presets: 10 },
  vehicle: 'Baller', plate: 'XMAS 24',
}

let id = 4
let state: EditorState = {
  items: [
    { id: 1, k: 'wreath', a: 'body', string: false }, { id: 2, k: 'antlers_lit', a: 'body', on: true, c: 'm', t: 'twinkle', string: false },
    { id: 3, k: 'string', a: 'body', on: true, c: 'w', t: 'chase', string: true, length: 5.12 }, { id: 4, k: 'sleigh', a: 'body', string: false },
  ],
  selected: 2, dirty: true, undo: true, power: true, mode: 'idle', points: 0, length: 0, bad: false, doors: false,
  anchors: [['body', 'Automatic'], ['chassis', 'Body'], ['bonnet', 'Bonnet'], ['boot', 'Boot'], ['door_fl', 'Front left'], ['door_fr', 'Front right']].map(([i, label]) => ({ id: i, label })),
}

export function mockState() {
  return state
}

export function mockOp(op: string, a: Record<string, any>): Result {
  const set = (p: Partial<EditorState>) => {
    state = { ...state, ...p }
    window.postMessage({ action: 'editor', data: state }, '*')
  }
  const patch = (p: object) => set({ items: state.items.map((x) => (x.id === a.id ? { ...x, ...p } : x)), dirty: true })
  if (op === 'place') set({ mode: a.key === 'string' ? 'string' : 'place', placing: a.key, selected: undefined, points: 0, length: 0 })
  else if (op === 'cancel' || op === 'finish') set({ mode: 'idle', placing: undefined })
  else if (op === 'down' && state.mode === 'place') {
    id++
    set({ mode: 'idle', items: [...state.items, { id, k: state.placing!, a: 'body', string: false, ...(catalog.find((c) => c.models.some((m) => m.key === state.placing))?.light ? { on: true, c: 'm', t: 'steady' } : {}) }], selected: id, placing: undefined, dirty: true })
  } else if (op === 'down' && state.mode === 'string') set({ points: state.points + 1, length: state.length + 0.8 })
  else if (op === 'select') set({ selected: a.id })
  else if (op === 'remove') set({ items: state.items.filter((x) => x.id !== a.id), selected: undefined, dirty: true })
  else if (op === 'clear') set({ items: [], selected: undefined, dirty: true })
  else if (op === 'doors') set({ doors: !state.doors })
  else if (op === 'power') set({ power: a.on })
  else if (op === 'set') patch({ ...(a.key && { k: a.key }), ...(a.anchor && { a: a.anchor }), ...(a.palette && { c: a.palette }), ...(a.pattern && { t: a.pattern }), ...(a.on !== undefined && { on: a.on }) })
  else if (op === 'save') return { ok: false, error: "You don't have enough: 1x Sleigh" }
  else if (op === 'presetAdd') return { ok: true, presets: [...mockOpen.presets, { id: 3, name: a.name, count: state.items.length, usable: true }] }
  else if (op === 'presetDelete') return { ok: true, presets: mockOpen.presets.filter((p) => p.id !== a.id) }
  return { ok: true }
}
