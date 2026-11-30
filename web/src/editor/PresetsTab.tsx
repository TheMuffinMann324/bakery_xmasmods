import { useState } from 'react'
import { Bookmark, Check, Plus, Trash2 } from 'lucide-react'
import { cn } from '@/lib/utils'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Empty, Label, toast } from '@/components/common'
import Confirm from './Confirm'
import { act, useStore } from './store'

export default function PresetsTab() {
  const s = useStore()
  const [name, setName] = useState('')
  const [busy, setBusy] = useState(false)
  const [remove, setRemove] = useState<{ id: number; name: string } | null>(null)
  const full = s.presets.length >= s.data.limits.presets
  const empty = s.state.items.length === 0

  const save = async () => {
    if (busy || full || empty) return
    setBusy(true)
    const res = await act('presetAdd', { name: name.trim() || 'My setup' })
    setBusy(false)
    if (res.ok && res.presets) {
      s.setPresets(res.presets)
      setName('')
      toast('Setup saved', 'success')
    }
  }

  return (
    <div className="flex h-full min-h-0 flex-col">
      <p className="mb-3 text-[11.5px] leading-relaxed text-white/45">Keep the way this vehicle is decorated and put it back any time. A setup fits the same model only, and you still need the decorations in it.</p>
      <div className="mb-4 flex gap-2">
        <Input value={name} maxLength={30} placeholder="Name this setup" className="h-8 text-[12.5px]" onChange={(e) => setName(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && save()} />
        <Button disabled={busy || full || empty} onClick={save}><Plus /> Keep</Button>
      </div>
      <Label className="mb-2"><span className="tnum">{s.presets.length} / {s.data.limits.presets}</span> setups</Label>
      <div className="-mr-1.5 min-h-0 flex-1 space-y-1 overflow-y-auto pr-1.5">
        {s.presets.length === 0 && <Empty icon={<Bookmark />} title="No setups yet">Decorate the vehicle, then keep it here.</Empty>}
        {s.presets.map((p) => (
          <div key={p.id} className={cn('flex items-center gap-2 rounded-md bg-white/[0.025] py-1.5 pr-1.5 pl-3', !p.usable && 'hatch')}>
            <div className="min-w-0 flex-1">
              <div className={cn('truncate text-[12.5px] font-bold', !p.usable && 'text-white/40')}>{p.name}</div>
              <div className="text-[10.5px] text-white/35">{p.usable ? `${p.count} decorations` : 'For another vehicle'}</div>
            </div>
            {p.usable && <Button size="sm" variant="secondary" onClick={() => act('load', { id: p.id })}><Check /> Use</Button>}
            <Button size="icon-sm" variant="ghost" className="hover:text-bad" aria-label="Delete setup" onClick={() => setRemove(p)}><Trash2 /></Button>
          </div>
        ))}
      </div>
      <Confirm
        open={!!remove}
        onOpenChange={(v) => !v && setRemove(null)}
        title={`Delete ${remove?.name ?? ''}?`}
        text="The setup is deleted. What's on the vehicle stays."
        confirm="Delete"
        onConfirm={async () => {
          const res = await act('presetDelete', { id: remove!.id })
          if (res.ok && res.presets) s.setPresets(res.presets)
        }}
      />
    </div>
  )
}
