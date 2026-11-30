import { useState } from 'react'
import { Lightbulb, Search } from 'lucide-react'
import { cn } from '@/lib/utils'
import { Input } from '@/components/ui/input'
import { Chip, Empty, PropImage, money } from '@/components/common'
import type { CatalogItem } from '@/lib/types'
import { act, available, useStore } from './store'

export default function CatalogTab() {
  const s = useStore()
  const [cat, setCat] = useState('all')
  const [query, setQuery] = useState('')
  const [owned, setOwned] = useState(false)
  const q = query.trim().toLowerCase()
  const items = s.data.catalog.filter((it) =>
    (cat === 'all' || it.cat === cat) &&
    (!q || it.label.toLowerCase().includes(q) || it.models.some((m) => m.label.toLowerCase().includes(q))) &&
    (!owned || available(s, it.id) > 0))
  return (
    <div className="flex h-full min-h-0 flex-col">
      <div className="space-y-2.5 pb-3">
        <div className="relative">
          <Search className="absolute top-1/2 left-3 size-3.5 -translate-y-1/2 text-white/30" />
          <Input value={query} onChange={(e) => setQuery(e.target.value)} placeholder="Search decorations" maxLength={30} className="h-8 pl-8 text-[12.5px]" />
        </div>
        <div className="flex flex-wrap gap-1">
          <Chip active={cat === 'all'} onClick={() => setCat('all')}>All</Chip>
          {s.data.categories.map((c) => <Chip key={c.id} active={cat === c.id} onClick={() => setCat(c.id)}>{c.label}</Chip>)}
        </div>
        {s.data.cost === 'item' && (
          <button type="button" onClick={() => setOwned(!owned)} className={cn('flex items-center gap-2 text-[11px] font-bold transition', owned ? 'text-white' : 'text-white/40 hover:text-white/70')}>
            <span className={cn('size-3 rounded-[3px] border', owned ? 'border-white bg-white' : 'border-white/30')} /> Only what I have
          </button>
        )}
      </div>
      <div className="-mr-1.5 min-h-0 flex-1 overflow-y-auto pr-1.5">
        {items.length === 0
          ? <Empty title="Nothing found">Try another category or search.</Empty>
          : <div className="grid grid-cols-2 gap-2 pb-1">{items.map((it) => <Card key={it.id} item={it} />)}</div>}
      </div>
    </div>
  )
}

function Card({ item }: { item: CatalogItem }) {
  const s = useStore()
  const [key, setKey] = useState(item.models[0].key)
  const left = available(s, item.id)
  const none = left <= 0
  const active = item.models.some((m) => m.key === s.state.placing)
  return (
    <div
      className={cn(
        'group relative overflow-hidden rounded-lg border transition-colors',
        active ? 'border-white/60 bg-white/[0.09]' : 'border-white/[0.06] bg-white/[0.025] hover:border-white/[0.16] hover:bg-white/[0.05]',
        none && !active && 'hatch',
      )}
    >
      <button type="button" className="block w-full px-2.5 pt-2.5 text-left" onClick={() => act('place', { key })}>
        <div className={cn("flex h-[92px] items-center justify-center", item.models.length > 1 && (item.models.length > 3 ? "pr-14" : "pr-7"))}>
          <PropImage k={key} className={cn('max-h-full max-w-full transition-transform duration-200 group-hover:scale-105', none && 'opacity-40 grayscale')} />
        </div>
        <div className="mt-1.5 truncate text-[12px] leading-tight font-bold text-white">{item.label}</div>
        <div className={cn('tnum mt-0.5 pb-2 text-[10.5px] font-bold', none ? 'text-bad/80' : 'text-white/40')}>
          {s.data.cost === 'item' ? (none ? 'None left' : `${left} left`) : s.data.cost === 'money' ? money(item.price) : item.models.length > 1 ? `${item.models.length} looks` : 'Free'}
        </div>
      </button>
      {item.light && <Lightbulb className="pointer-events-none absolute top-2.5 left-2.5 size-3.5 text-warn/80" />}
      {item.models.length > 1 && (
        <div className="absolute top-1.5 right-1.5 flex max-h-[96px] flex-col flex-wrap-reverse gap-1">
          {item.models.map((m) => (
            <button
              key={m.key}
              type="button"
              title={m.label}
              aria-label={m.label}
              onClick={() => {
                setKey(m.key)
                act('place', { key: m.key })
              }}
              className={cn('flex size-6 items-center justify-center rounded-[5px] border bg-panel/85 p-0.5 transition', key === m.key ? 'border-white/60' : 'border-white/[0.08] opacity-60 hover:opacity-100')}
            >
              <PropImage k={m.key} className="size-full drop-shadow-none" />
            </button>
          ))}
        </div>
      )}
    </div>
  )
}
