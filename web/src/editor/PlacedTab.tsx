import { useState } from 'react'
import { Lightbulb, LightbulbOff, PackageOpen, Trash2 } from 'lucide-react'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Chip, Empty, Label, PropImage } from '@/components/common'
import Confirm from './Confirm'
import { act, useStore } from './store'

export default function PlacedTab() {
  const s = useStore()
  const { items, selected } = s.state
  const [clear, setClear] = useState(false)
  const lit = items.filter((p) => p.on !== undefined)
  const coloured = lit.filter((p) => !s.byKey.get(p.k)?.item.fixed)
  const allOn = lit.length > 0 && lit.every((p) => p.on)
  const same = <T,>(get: (p: (typeof lit)[number]) => T) => (lit.length > 0 && lit.every((p) => get(p) === get(lit[0])) ? get(lit[0]) : undefined)
  return (
    <div className="flex h-full min-h-0 flex-col">
      {lit.length > 0 && (
        <div className="mb-3 space-y-2.5 rounded-lg border border-white/[0.06] bg-white/[0.025] p-3">
          <div className="flex items-center justify-between">
            <Label>All lights</Label>
            <Chip active={allOn} onClick={() => act('setAll', { on: !allOn })}>{allOn ? 'On' : 'Off'}</Chip>
          </div>
          <div className="grid grid-cols-4 gap-1">
            {s.data.palettes.map((p) => (
              <Chip key={p.id} active={coloured.length > 0 && coloured.every((x) => x.c === p.id)} onClick={() => act('setAll', { palette: p.id })} className="px-1">
                <Swatch colours={p.swatch} /> {p.label}
              </Chip>
            ))}
          </div>
          <div className="flex flex-wrap gap-1">
            {s.data.patterns.map((p) => <Chip key={p.id} active={same((x) => x.t) === p.id} onClick={() => act('setAll', { pattern: p.id })} className="flex-1 px-1.5">{p.label}</Chip>)}
          </div>
        </div>
      )}
      <div className="mb-2 flex items-center justify-between">
        <Label><span className="tnum">{items.length} / {s.data.limits.decorations}</span> placed</Label>
        {items.length > 0 && <Button size="xs" variant="ghost" className="hover:text-bad" onClick={() => setClear(true)}><Trash2 /> Take everything off</Button>}
      </div>
      <div className="-mr-1.5 min-h-0 flex-1 overflow-y-auto pr-1.5">
        {items.length === 0 && <Empty icon={<PackageOpen />} title="Nothing on it yet">Pick something from the catalogue and click the vehicle.</Empty>}
        <div className="space-y-1">
          {items.map((p) => {
            const ref = s.byKey.get(p.k)
            const on = selected === p.id
            return (
              <div
                key={p.id}
                onClick={() => act('select', { id: p.id })}
                className={cn('group flex cursor-pointer items-center gap-3 rounded-md border px-2 py-1.5 transition-colors', on ? 'border-white/30 bg-white/[0.09]' : 'border-transparent bg-white/[0.025] hover:bg-white/[0.06]')}
              >
                <PropImage k={p.k} className="size-9 shrink-0" />
                <div className="min-w-0 flex-1">
                  <div className="truncate text-[12.5px] font-bold">{ref?.item.label ?? p.k}</div>
                  <div className="truncate text-[10.5px] text-white/35">
                    {p.string ? `${(p.length ?? 0).toFixed(1)} m` : s.state.anchors.find((a) => a.id === p.a)?.label ?? 'Body'}
                    {ref && ref.item.models.length > 1 && ` · ${ref.label}`}
                  </div>
                </div>
                {p.on !== undefined && (
                  <button
                    type="button"
                    aria-label={p.on ? 'Turn off' : 'Turn on'}
                    className={cn('flex size-7 items-center justify-center rounded-md transition hover:bg-white/[0.08] [&_svg]:size-3.5', p.on ? 'text-warn' : 'text-white/30')}
                    onClick={(e) => { e.stopPropagation(); act('set', { id: p.id, on: !p.on }) }}
                  >
                    {p.on ? <Lightbulb /> : <LightbulbOff />}
                  </button>
                )}
                <button
                  type="button"
                  aria-label="Take off"
                  className="flex size-7 items-center justify-center rounded-md text-white/30 transition hover:bg-bad/12 hover:text-bad [&_svg]:size-3.5"
                  onClick={(e) => { e.stopPropagation(); act('remove', { id: p.id }) }}
                >
                  <Trash2 />
                </button>
              </div>
            )
          })}
        </div>
      </div>
      <Confirm open={clear} onOpenChange={setClear} title="Take everything off?" text="Removes every decoration from the vehicle. Nothing is final until you save, and undo brings it back." confirm="Take off" onConfirm={() => act('clear')} />
    </div>
  )
}

export function Swatch({ colours }: { colours: string[] }) {
  return (
    <span className="flex size-2.5 shrink-0 overflow-hidden rounded-full">
      {colours.map((c) => <span key={c} className="h-full flex-1" style={{ background: c }} />)}
    </span>
  )
}
