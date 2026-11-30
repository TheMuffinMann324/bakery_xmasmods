import { useEffect, useMemo, useState, type ReactNode } from 'react'
import { AlertTriangle, Bookmark, Car, Gift, Save, X } from 'lucide-react'
import { cn } from '@/lib/utils'
import { ed } from '@/lib/nui'
import type { EditorState, OpenData, Preset } from '@/lib/types'
import { Button } from '@/components/ui/button'
import { Logo, Toaster, money } from '@/components/common'
import { StoreContext, act, bill, countUsed, useStore, type Store } from './store'
import CatalogTab from './CatalogTab'
import PlacedTab from './PlacedTab'
import PresetsTab from './PresetsTab'
import Inspector from './Inspector'
import Confirm from './Confirm'
import World from './World'
import Hud from './Hud'

const TABS = [
  { id: 'catalog', label: 'Catalogue', icon: Gift },
  { id: 'placed', label: 'On the vehicle', icon: Car },
  { id: 'presets', label: 'Saved setups', icon: Bookmark },
] as const
type Tab = (typeof TABS)[number]['id']

export default function Editor({ data, state }: { data: OpenData; state: EditorState }) {
  const [tab, setTab] = useState<Tab>('catalog')
  const [presets, setPresets] = useState<Preset[]>(data.presets)
  const [leave, setLeave] = useState(false)
  const [shifted, setShifted] = useState(false)

  const byKey = useMemo(() => {
    const map: Store['byKey'] = new Map()
    for (const item of data.catalog) for (const m of item.models) map.set(m.key, { item, label: m.label })
    return map
  }, [data])
  const store: Store = { data, state, presets, setPresets, byKey, used: countUsed(state, byKey) }

  const requestClose = () => (state.dirty ? setLeave(true) : act('close'))

  useEffect(() => {
    const typing = (e: KeyboardEvent) => ['INPUT', 'TEXTAREA'].includes((e.target as HTMLElement)?.tagName)
    const down = (e: KeyboardEvent) => {
      if (document.querySelector('[role="dialog"], [role="listbox"]')) return
      if (e.key === 'Shift' && !e.repeat) {
        setShifted(true)
        ed('again', { on: true })
      }
      if (typing(e)) {
        if (e.key === 'Escape') (e.target as HTMLElement).blur()
        return
      }
      if (e.key === 'Escape') {
        if (state.mode === 'place' || state.mode === 'string') act('cancel')
        else if (state.selected) act('select', { id: 0 })
        else requestClose()
      } else if (e.key === 'Enter' && state.mode === 'string') act('finish')
      else if (e.key === 'Delete' && state.selected) act('remove', { id: state.selected })
      else if (e.key.toLowerCase() === 'z' && e.ctrlKey) act('undo')
    }
    const up = (e: KeyboardEvent) => {
      if (e.key !== 'Shift') return
      setShifted(false)
      ed('again', { on: false })
    }
    window.addEventListener('keydown', down)
    window.addEventListener('keyup', up)
    return () => {
      window.removeEventListener('keydown', down)
      window.removeEventListener('keyup', up)
    }
  })

  const current = TABS.find((t) => t.id === tab)!
  return (
    <StoreContext.Provider value={store}>
      <div className="fixed inset-0">
        <World />
        <div className="fade-up grain absolute top-5 bottom-5 left-5 grid w-[380px] grid-cols-[52px_minmax(0,1fr)] grid-rows-[64px_minmax(0,1fr)_auto] overflow-hidden rounded-xl border border-white/[0.09] bg-panel shadow-[0_24px_64px_rgba(0,0,0,0.85)] motion-reduce:animate-none">
          <div className="grid place-items-center"><Logo className="size-8" /></div>
          <header className="flex min-w-0 items-center justify-between gap-3 pr-3 pl-2">
            <div className="min-w-0">
              <p className="truncate text-[10px] leading-tight font-extrabold tracking-[0.17em] text-white/50 uppercase">{data.vehicle && data.vehicle !== 'NULL' ? `${data.vehicle} · ` : ''}{data.plate}</p>
              <h1 className="mt-1 truncate text-[20px] leading-none font-black tracking-tight text-white uppercase">{current.label}</h1>
            </div>
            <Button variant="ghost" size="icon" aria-label="Leave" className="shrink-0 text-white/55 hover:text-white" onClick={requestClose}><X /></Button>
          </header>
          <nav aria-label="Sections" className="row-span-2 flex flex-col items-center gap-1.5 pt-1.5">
            {TABS.map((t) => (
              <NavButton key={t.id} active={tab === t.id} label={t.label} badge={t.id === 'placed' ? state.items.length : 0} onClick={() => setTab(t.id)}><t.icon /></NavButton>
            ))}
          </nav>
          <main className="mr-2.5 mb-2.5 min-h-0 min-w-0 rounded-lg border border-white/[0.06] bg-panel-2 p-3 shadow-[inset_0_1px_2px_rgba(0,0,0,0.22)]">
            <div key={tab} className="fade-up h-full motion-reduce:animate-none">
              {tab === 'catalog' && <CatalogTab />}
              {tab === 'placed' && <PlacedTab />}
              {tab === 'presets' && <PresetsTab />}
            </div>
          </main>
          <SaveBar />
        </div>
        {state.mode === 'idle' || state.mode === 'grab' || state.mode === 'drag' ? <Inspector key={state.selected} /> : null}
        <Hud shifted={shifted} />
        <Toaster />
        <Confirm open={leave} onOpenChange={setLeave} title="Leave without saving?" text="The vehicle goes back to how it was before. Nothing is used up." confirm="Leave" onConfirm={() => act('close')} />
      </div>
    </StoreContext.Provider>
  )
}

function SaveBar() {
  const s = useStore()
  const [saving, setSaving] = useState(false)
  const { cost, missing, back } = bill(s)
  const { dirty } = s.state
  const save = async () => {
    setSaving(true)
    await act('save')
    setSaving(false)
  }
  const summary = !dirty
    ? 'Nothing changed yet'
    : missing.length
      ? `Missing ${missing.join(', ')}`
      : s.data.cost === 'money'
        ? cost > 0 ? `Costs ${money(cost)}` : cost < 0 ? `You get ${money(-cost)} back` : 'No charge'
        : s.data.cost === 'item' && back.length ? `You get back ${back.join(', ')}` : 'Ready to save'
  return (
    <div className="col-start-2 mr-2.5 mb-2.5 flex items-center gap-3 rounded-lg border border-white/[0.06] bg-raised py-1.5 pr-1.5 pl-3">
      {missing.length && dirty ? <AlertTriangle className="size-3.5 shrink-0 text-warn" /> : <span className={cn('size-1.5 shrink-0 rounded-full', dirty ? 'pulse-dot bg-warn' : 'bg-white/20')} />}
      <span className={cn('line-clamp-2 min-w-0 flex-1 text-[11px] leading-tight', missing.length && dirty ? 'text-warn' : 'text-white/45')}>{summary}</span>
      <Button disabled={!dirty || saving || missing.length > 0} onClick={save}><Save /> Save</Button>
    </div>
  )
}

function NavButton({ active, label, badge, onClick, children }: { active: boolean; label: string; badge: number; onClick: () => void; children: ReactNode }) {
  return (
    <button
      type="button"
      aria-label={label}
      aria-current={active ? 'page' : undefined}
      onClick={onClick}
      className={cn(
        'group relative flex size-9 shrink-0 items-center justify-center rounded-md transition-colors duration-150 focus-visible:ring-2 focus-visible:ring-white/65 focus-visible:outline-none [&_svg]:size-[17px]',
        active ? 'bg-white text-ink' : 'text-white/45 hover:bg-white/[0.07] hover:text-white',
      )}
    >
      {children}
      {badge > 0 && <span className={cn('tnum absolute -top-1 -right-1 flex h-4 min-w-4 items-center justify-center rounded-full px-1 text-[9px] font-black', active ? 'bg-ink text-white ring-1 ring-white/30' : 'bg-white text-ink')}>{badge}</span>}
      <span aria-hidden="true" className="pointer-events-none absolute left-full z-20 ml-3 rounded-[5px] bg-white px-2 py-1 text-[10.5px] font-extrabold tracking-[0.07em] whitespace-nowrap text-ink uppercase opacity-0 shadow-lg transition-opacity group-hover:opacity-100 group-aria-[current]:hidden">{label}</span>
    </button>
  )
}
