import { createContext, useContext } from 'react'
import type { CatalogItem, EditorState, OpenData, Preset } from '@/lib/types'
import { ed } from '@/lib/nui'
import { toast } from '@/components/common'

export interface Store {
  data: OpenData
  state: EditorState
  presets: Preset[]
  setPresets: (p: Preset[]) => void
  byKey: Map<string, { item: CatalogItem; label: string }>
  /** how many of each catalogue item are on the car right now */
  used: Record<string, number>
}

export const StoreContext = createContext<Store>(null!)
export const useStore = () => useContext(StoreContext)

/** Sends an operation and shows why when it's refused. */
export async function act(op: string, args?: Record<string, unknown>) {
  const res = await ed(op, args)
  if (!res.ok && res.error) toast(res.error, 'error')
  return res
}

export function countUsed(state: EditorState, byKey: Store['byKey']) {
  const out: Record<string, number> = {}
  for (const p of state.items) {
    const id = byKey.get(p.k)?.item.id
    if (id) out[id] = (out[id] ?? 0) + 1
  }
  return out
}

/** Items still available to place: carried + already on the car - used in this setup. */
export function available(s: Store, id: string) {
  if (s.data.cost !== 'item') return Infinity
  return (s.data.stock[id] ?? 0) + (s.data.base[id] ?? 0) - (s.used[id] ?? 0)
}

/** What saving would cost (money mode, negative = refund) and which items are short (item mode). */
export function bill(s: Store) {
  let cost = 0
  const missing: string[] = []
  const back: string[] = []
  for (const it of s.data.catalog) {
    const diff = (s.used[it.id] ?? 0) - (s.data.base[it.id] ?? 0)
    if (diff > 0) cost += it.price * diff
    if (diff < 0) {
      cost -= Math.floor((it.price * -diff * s.data.refund) / 100)
      back.push(`${-diff}x ${it.label}`)
    }
    if (diff > 0 && s.data.cost === 'item' && (s.data.stock[it.id] ?? 0) < diff) missing.push(`${diff - (s.data.stock[it.id] ?? 0)}x ${it.label}`)
  }
  return { cost, missing, back }
}
