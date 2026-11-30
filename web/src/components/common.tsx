import { useEffect, useId, useRef, useState, type ReactNode } from 'react'
import { cn } from '@/lib/utils'

// The Bakery B-snap mark (same as bakery_racing / bakery_saferobbery).
const B_PATH =
  'M155 118 L274 118 C327 118 353 146 353 188 C353 214 340 234 321 243 C352 253 370 277 370 312 C370 359 336 390 279 390 L155 390Z M216 171 L268 171 C288 171 299 181 299 197 C299 214 288 224 268 224 L216 224Z M216 278 L277 278 C300 278 313 288 313 307 C313 327 300 338 277 338 L216 338Z'

export function Logo({ className, still, color = '#f6f6f5' }: { className?: string; still?: boolean; color?: string }) {
  const id = useId().replace(/:/g, '')
  return (
    <svg viewBox="0 0 512 512" className={cn(still && 'snap-still', className)} role="img" aria-label="Bakery">
      <defs>
        <path id={`b-${id}`} fillRule="evenodd" d={B_PATH} />
        <clipPath id={`top-${id}`}><path d="M0 0H512V212.56L0 274Z" /></clipPath>
        <clipPath id={`bottom-${id}`}><path d="M0 284L512 222.56V512H0Z" /></clipPath>
        <mask id={`stripes-${id}`} maskUnits="userSpaceOnUse" x="0" y="0" width="512" height="512">
          <rect width="512" height="512" fill="white" />
          <path d="M80 233.8L420 131.8 M80 246.8L420 144.8 M80 377.8L420 275.8 M80 390.8L420 288.8" fill="none" stroke="black" strokeWidth="3" />
        </mask>
      </defs>
      <g transform="matrix(1 0 -.13 1 33.28 0)" fill={color}>
        <g className="snap-top"><g clipPath={`url(#top-${id})`}><use href={`#b-${id}`} mask={`url(#stripes-${id})`} /></g></g>
        <g className="snap-bottom"><g clipPath={`url(#bottom-${id})`}><use href={`#b-${id}`} mask={`url(#stripes-${id})`} /></g></g>
      </g>
    </svg>
  )
}

export function Kbd({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <kbd className={cn('inline-flex h-5 min-w-5 items-center justify-center rounded-[4px] bg-[#f2f2f2] px-1.5 font-sans text-[10px] font-black tracking-[0.04em] text-ink uppercase shadow-[inset_0_-2px_0_rgba(0,0,0,0.2)]', className)}>
      {children}
    </kbd>
  )
}

export function Empty({ title, children, icon }: { title: string; children?: ReactNode; icon?: ReactNode }) {
  return (
    <div className="hatch flex flex-col items-center justify-center gap-2 rounded-lg border border-dashed border-white/[0.08] px-6 py-10 text-center">
      {icon && <div className="text-white/25 [&_svg]:size-5">{icon}</div>}
      <p className="text-[12.5px] font-extrabold tracking-[0.06em] text-white/65 uppercase">{title}</p>
      {children && <p className="text-xs text-white/30">{children}</p>}
    </div>
  )
}

export function PropImage({ k, className }: { k: string; className?: string }) {
  return <img src={`./props/${k}.webp`} alt="" draggable={false} loading="lazy" className={cn('pointer-events-none object-contain drop-shadow-[0_4px_8px_rgba(0,0,0,0.45)]', className)} />
}

export function Label({ children, className }: { children: ReactNode; className?: string }) {
  return <h4 className={cn('text-[10px] font-extrabold tracking-[0.14em] text-white/40 uppercase', className)}>{children}</h4>
}

export function Segmented<T extends string>({ value, onChange, options }: { value: T; onChange: (v: T) => void; options: { value: T; label: ReactNode }[] }) {
  return (
    <div className="flex gap-1 rounded-md bg-white/[0.05] p-0.5">
      {options.map((o) => (
        <button
          key={o.value}
          type="button"
          onClick={() => onChange(o.value)}
          className={cn('h-7 flex-1 rounded-[5px] px-2 text-[10px] font-extrabold tracking-[0.06em] whitespace-nowrap uppercase transition', value === o.value ? 'bg-white text-ink' : 'text-white/50 hover:text-white')}
        >
          {o.label}
        </button>
      ))}
    </div>
  )
}

export function Chip({ active, onClick, children, className }: { active: boolean; onClick: () => void; children: ReactNode; className?: string }) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={cn('flex h-7 items-center justify-center gap-1.5 rounded-[5px] px-2.5 text-[10px] font-extrabold tracking-[0.06em] whitespace-nowrap uppercase transition', active ? 'bg-white text-ink' : 'bg-white/[0.05] text-white/55 hover:bg-white/[0.1] hover:text-white', className)}
    >
      {children}
    </button>
  )
}

/** Fires once on press, then repeats while held. `held` is true for the repeats, so a hold is one undo step. */
export function HoldButton({ onStep, children, className, label }: { onStep: (held: boolean) => void; children: ReactNode; className?: string; label: string }) {
  const fn = useRef(onStep)
  fn.current = onStep
  const timer = useRef(0)
  const stop = () => window.clearTimeout(timer.current)
  useEffect(() => stop, [])
  const start = () => {
    stop()
    fn.current(false)
    const again = () => {
      fn.current(true)
      timer.current = window.setTimeout(again, 55)
    }
    timer.current = window.setTimeout(again, 330)
  }
  return (
    <button
      type="button"
      aria-label={label}
      onPointerDown={(e) => { if (e.button === 0) start() }}
      onPointerUp={stop}
      onPointerLeave={stop}
      onKeyDown={(e) => { if (e.key === 'Enter' && !e.repeat) fn.current(false) }}
      className={cn('flex h-8 w-9 items-center justify-center text-white/55 transition hover:bg-white/[0.08] hover:text-white active:bg-white active:text-ink [&_svg]:size-3.5', className)}
    >
      {children}
    </button>
  )
}

// ---------- toasts ----------

type ToastKind = 'success' | 'error' | 'info'
interface Toast { id: number; message: string; kind: ToastKind }
let nextId = 1
const listeners = new Set<(t: Toast[]) => void>()
let toasts: Toast[] = []

export function toast(message: string, kind: ToastKind = 'info') {
  const t = { id: nextId++, message, kind }
  toasts = [...toasts.slice(-2), t]
  listeners.forEach((l) => l(toasts))
  window.setTimeout(() => {
    toasts = toasts.filter((x) => x.id !== t.id)
    listeners.forEach((l) => l(toasts))
  }, 4200)
}

export function Toaster() {
  const [items, setItems] = useState<Toast[]>(toasts)
  useEffect(() => {
    listeners.add(setItems)
    return () => { listeners.delete(setItems) }
  }, [])
  return (
    <div className="pointer-events-none fixed bottom-28 left-1/2 z-[60] flex -translate-x-1/2 flex-col items-center gap-2">
      {items.map((t) => (
        <div
          key={t.id}
          className={cn(
            'pop-in flex items-center gap-2 rounded-md border px-3.5 py-2 text-[11px] font-extrabold tracking-[0.05em] uppercase shadow-[0_12px_32px_rgba(0,0,0,0.6)]',
            t.kind === 'error' && 'border-bad/25 bg-[#1a1113] text-bad',
            t.kind === 'success' && 'border-transparent bg-white text-ink',
            t.kind === 'info' && 'border-white/[0.08] bg-raised text-white',
          )}
        >
          {t.message}
        </div>
      ))}
    </div>
  )
}

export function money(n: number) {
  return '$' + Math.round(n).toLocaleString('en-US')
}
