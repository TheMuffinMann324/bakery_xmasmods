import { useState, type ReactNode } from 'react'
import { ArrowDown, ArrowLeft, ArrowRight, ArrowUp, Copy, FlipHorizontal2, Minus, Move, Plus, RotateCcw, RotateCw, Trash2, X } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select'
import { Switch } from '@/components/ui/switch'
import { Chip, HoldButton, Label, PropImage, Segmented } from '@/components/common'
import { act, useStore } from './store'
import { Swatch } from './PlacedTab'

const STEPS = { fine: { move: 0.005, turn: 1 }, normal: { move: 0.02, turn: 5 }, big: { move: 0.1, turn: 45 } }
type Step = keyof typeof STEPS

export default function Inspector() {
  const s = useStore()
  const [step, setStep] = useState<Step>('normal')
  const p = s.state.items.find((x) => x.id === s.state.selected)
  const ref = p && s.byKey.get(p.k)
  if (!p || !ref) return null
  const { item } = ref
  const id = p.id
  const nudge = (axis: string, dir: number) => (held: boolean) => act('nudge', { id, axis, by: STEPS[step].move * dir, held })
  const rotate = (axis: string, dir: number) => (held: boolean) => act('rotate', { id, axis, by: STEPS[step].turn * dir, held })
  const set = (patch: Record<string, unknown>) => act('set', { id, ...patch })

  return (
    <aside className="slide-in-right grain absolute top-5 right-5 bottom-5 flex w-[296px] flex-col overflow-hidden rounded-xl border border-white/[0.09] bg-panel shadow-[0_24px_64px_rgba(0,0,0,0.85)]">
      <header className="flex items-center gap-3 px-4 pt-3.5 pb-3">
        <PropImage k={p.k} className="size-11 shrink-0" />
        <div className="min-w-0 flex-1">
          <p className="text-[10px] leading-tight font-extrabold tracking-[0.17em] text-white/50 uppercase">Selected</p>
          <h2 className="mt-1 truncate text-[17px] leading-none font-black tracking-tight text-white uppercase">{item.label}</h2>
        </div>
        <Button variant="ghost" size="icon-sm" aria-label="Deselect" onClick={() => act('select', { id: 0 })}><X /></Button>
      </header>
      <div className="mx-2.5 mb-2.5 min-h-0 flex-1 space-y-4 overflow-y-auto rounded-lg border border-white/[0.06] bg-panel-2 p-3 shadow-[inset_0_1px_2px_rgba(0,0,0,0.22)]">
        {item.models.length > 1 && (
          <Section title="Look">
            <div className="grid grid-cols-4 gap-1.5">
              {item.models.map((m) => (
                <button
                  key={m.key}
                  type="button"
                  title={m.label}
                  aria-label={m.label}
                  onClick={() => set({ key: m.key })}
                  className={`flex aspect-square items-center justify-center rounded-md border p-1 transition ${p.k === m.key ? 'border-white/60 bg-white/[0.09]' : 'border-white/[0.06] bg-white/[0.025] hover:border-white/[0.2]'}`}
                >
                  <PropImage k={m.key} className="size-full" />
                </button>
              ))}
            </div>
          </Section>
        )}

        {item.light && (
          <Section title="Lights" side={<Switch checked={!!p.on} onCheckedChange={(on) => set({ on })} />}>
            {!item.fixed && (
              <div className="grid grid-cols-2 gap-1">
                {s.data.palettes.map((c) => <Chip key={c.id} active={p.c === c.id} onClick={() => set({ palette: c.id })}><Swatch colours={c.swatch} /> {c.label}</Chip>)}
              </div>
            )}
            <div className="flex flex-wrap gap-1">
              {s.data.patterns.map((t) => <Chip key={t.id} active={p.t === t.id} onClick={() => set({ pattern: t.id })} className="flex-1 px-1.5">{t.label}</Chip>)}
            </div>
          </Section>
        )}

        {p.string ? (
          <p className="text-[11.5px] leading-relaxed text-white/40">
            <span className="tnum font-bold text-white/70">{(p.length ?? 0).toFixed(1)} m</span> of lights, laid over the bodywork. To change its path, take it off and lay it again.
          </p>
        ) : (
          <>
            <Section title="Step">
              <Segmented<Step> value={step} onChange={setStep} options={[{ value: 'fine', label: 'Fine' }, { value: 'normal', label: 'Normal' }, { value: 'big', label: 'Big' }]} />
            </Section>
            <Section title="Position">
              <div className="divide-y divide-white/[0.04] overflow-hidden rounded-lg border border-white/[0.06] bg-white/[0.025]">
                <Axis label="Left / right" minus={nudge('x', -1)} plus={nudge('x', 1)} a={<ArrowLeft />} b={<ArrowRight />} />
                <Axis label="Back / forward" minus={nudge('y', -1)} plus={nudge('y', 1)} a={<ArrowDown />} b={<ArrowUp />} />
                <Axis label="Down / up" minus={nudge('z', -1)} plus={nudge('z', 1)} a={<ArrowDown />} b={<ArrowUp />} />
                <Axis label="In / out" minus={nudge('depth', -1)} plus={nudge('depth', 1)} a={<Minus />} b={<Plus />} />
              </div>
            </Section>
            <Section title="Rotation" side={<Button size="xs" variant="ghost" onClick={() => act('level', { id })}>Stand up</Button>}>
              <div className="divide-y divide-white/[0.04] overflow-hidden rounded-lg border border-white/[0.06] bg-white/[0.025]">
                <Axis label="Turn" minus={rotate('turn', 1)} plus={rotate('turn', -1)} a={<RotateCcw />} b={<RotateCw />} />
                <Axis label="Tilt" minus={rotate('tilt', -1)} plus={rotate('tilt', 1)} a={<RotateCcw />} b={<RotateCw />} />
                <Axis label="Lean" minus={rotate('lean', -1)} plus={rotate('lean', 1)} a={<RotateCcw />} b={<RotateCw />} />
              </div>
            </Section>
            <Section title="Fixed to">
              <Select value={p.a} onValueChange={(anchor) => set({ anchor })}>
                <SelectTrigger className="h-8 rounded-[5px] border-white/[0.06] bg-black/40 text-[12.5px] font-bold"><SelectValue /></SelectTrigger>
                <SelectContent>{s.state.anchors.map((a) => <SelectItem key={a.id} value={a.id}>{a.label}</SelectItem>)}</SelectContent>
              </Select>
              <p className="text-[11px] leading-snug text-white/35">Moves with this part when it opens.</p>
            </Section>
          </>
        )}
      </div>
      <footer className="grid grid-cols-2 gap-1.5 px-2.5 pb-2.5">
        {!p.string && <Button variant="secondary" onClick={() => act('move', { id })}><Move /> Move</Button>}
        {!p.string && <Button variant="secondary" onClick={() => act('duplicate', { id })}><Copy /> Duplicate</Button>}
        <Button variant="secondary" onClick={() => act('mirror', { id })}><FlipHorizontal2 /> Mirror</Button>
        <Button variant="destructive" onClick={() => act('remove', { id })}><Trash2 /> Take off</Button>
      </footer>
    </aside>
  )
}

function Section({ title, side, children }: { title: string; side?: ReactNode; children: ReactNode }) {
  return (
    <section className="space-y-2">
      <div className="flex min-h-5 items-center justify-between"><Label>{title}</Label>{side}</div>
      {children}
    </section>
  )
}

function Axis({ label, minus, plus, a, b }: { label: string; minus: (held: boolean) => void; plus: (held: boolean) => void; a: ReactNode; b: ReactNode }) {
  return (
    <div className="flex items-center justify-between pl-3">
      <span className="text-[12px] font-medium text-white/80">{label}</span>
      <div className="flex border-l border-white/[0.04]">
        <HoldButton label={`${label} -`} onStep={minus}>{a}</HoldButton>
        <HoldButton label={`${label} +`} onStep={plus}>{b}</HoldButton>
      </div>
    </div>
  )
}
