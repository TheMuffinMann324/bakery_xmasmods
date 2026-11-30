import { DoorClosed, DoorOpen, Lightbulb, LightbulbOff, Undo2 } from 'lucide-react'
import { cn } from '@/lib/utils'
import { Kbd } from '@/components/common'
import { act, useStore } from './store'

const VIEWS = [['front', 'Front'], ['left', 'Left'], ['right', 'Right'], ['back', 'Back'], ['top', 'Top']] as const

// The view buttons, and only the keys that matter right now, along the bottom.
export default function Hud({ shifted }: { shifted: boolean }) {
  const { state } = useStore()
  const placing = state.mode === 'place'
  const string = state.mode === 'string'
  const keys: [string, string][] = placing
    ? [['Click', 'Put it here'], ['Scroll', 'Turn'], ['Shift', 'Place several']]
    : string
      ? [['Click', state.points ? 'Next point' : 'Start here'], ...(state.points > 1 ? [['Enter', 'Finish'] as [string, string]] : [])]
      : state.mode === 'drag'
        ? [['Scroll', 'Turn']]
        : state.selected
          ? [['Drag', 'Move it'], ['Del', 'Take off'], ['Right drag', 'Look round']]
          : [['Click', 'Select'], ['Drag', 'Look round'], ['Scroll', 'Zoom']]
  return (
    <div className={cn('pointer-events-none absolute inset-y-0 left-[404px] z-10', state.selected ? 'right-[336px]' : 'right-5')}>
      <div className="absolute inset-x-2 bottom-6 flex flex-col items-center gap-2">
        <div className="pointer-events-auto flex items-center gap-1 rounded-lg border border-white/[0.07] bg-panel/92 p-1 shadow-[0_12px_40px_rgba(0,0,0,0.7)] backdrop-blur-md">
          {VIEWS.map(([id, label]) => (
            <button key={id} type="button" onClick={() => act('view', { view: id })} className="h-7 rounded-[5px] px-2.5 text-[10px] font-extrabold tracking-[0.06em] text-white/55 uppercase transition hover:bg-white/[0.08] hover:text-white">{label}</button>
          ))}
          <span className="mx-1 h-4 w-px bg-white/[0.12]" />
          <button type="button" aria-label="Undo" disabled={!state.undo} onClick={() => act('undo')} className="flex size-7 items-center justify-center rounded-[5px] text-white/55 transition hover:bg-white/[0.08] hover:text-white disabled:opacity-30 [&_svg]:size-3.5"><Undo2 /></button>
          <button type="button" aria-label="Open and close doors" title="Open and close doors" onClick={() => act('doors')} className={cn('flex size-7 items-center justify-center rounded-[5px] transition hover:bg-white/[0.08] [&_svg]:size-3.5', state.doors ? 'text-white' : 'text-white/40')}>{state.doors ? <DoorOpen /> : <DoorClosed />}</button>
          <button type="button" aria-label="Preview lights" onClick={() => act('power', { on: !state.power })} className={cn('flex size-7 items-center justify-center rounded-[5px] transition hover:bg-white/[0.08] [&_svg]:size-3.5', state.power ? 'text-warn' : 'text-white/40')}>{state.power ? <Lightbulb /> : <LightbulbOff />}</button>
        </div>
        <div className="flex flex-wrap items-center justify-center gap-x-4 gap-y-1.5 rounded-lg border border-white/[0.07] bg-panel/92 px-5 py-2.5 shadow-[0_12px_40px_rgba(0,0,0,0.7)] backdrop-blur-md">
          {keys.map(([k, label]) => (
            <span key={k} className="flex items-center gap-2 whitespace-nowrap">
              <Kbd className={cn('h-6 min-w-6 text-[11px]', k === 'Shift' && shifted && 'bg-good')}>{k}</Kbd>
              <span className="text-[12px] font-extrabold tracking-[0.03em] text-white uppercase">{label}</span>
            </span>
          ))}
          <span className="h-5 w-px bg-white/[0.12]" />
          <span className="flex items-center gap-2 whitespace-nowrap">
            <Kbd className="h-6 min-w-6 bg-white/45 text-[11px]">Esc</Kbd>
            <span className="text-[12px] font-extrabold tracking-[0.03em] text-white/55 uppercase">{string && state.points > 0 ? 'Step back' : placing || string ? 'Cancel' : state.selected ? 'Deselect' : 'Leave'}</span>
          </span>
        </div>
      </div>
    </div>
  )
}
