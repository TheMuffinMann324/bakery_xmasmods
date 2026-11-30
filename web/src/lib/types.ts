export interface Model { key: string; label: string }
export interface CatalogItem {
  id: string; cat: string; label: string; price: number
  light: boolean; fixed: boolean; string: boolean; models: Model[]
}
export interface Category { id: string; label: string }
export interface Palette { id: string; label: string; swatch: string[] }
export interface Pattern { id: string; label: string }
export interface Preset { id: number; name: string; count: number; usable: boolean }

export interface OpenData {
  catalog: CatalogItem[]
  categories: Category[]
  palettes: Palette[]
  patterns: Pattern[]
  cost: 'item' | 'money' | 'free'
  refund: number
  /** what the player carries, by catalogue id (item mode) */
  stock: Record<string, number>
  /** what is on the car as saved, by catalogue id */
  base: Record<string, number>
  presets: Preset[]
  limits: { decorations: number; strings: number; length: number; presets: number }
  vehicle: string
  plate: string
  stale?: Record<string, number> | null
}

export interface Placed {
  id: number; k: string; a: string
  on?: boolean; c?: string; t?: string
  string: boolean; length?: number
}

export type Mode = 'idle' | 'place' | 'string' | 'grab' | 'drag'

export interface EditorState {
  items: Placed[]
  selected?: number
  dirty: boolean
  undo: boolean
  power: boolean
  mode: Mode
  placing?: string
  points: number
  length: number
  bad: boolean
  doors: boolean
  anchors: { id: string; label: string }[]
}

export interface Result { ok: boolean; error?: string; presets?: Preset[]; over?: boolean }
