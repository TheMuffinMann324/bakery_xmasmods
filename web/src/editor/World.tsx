import { useEffect, useRef, useState } from 'react'
import { cn } from '@/lib/utils'
import { ed } from '@/lib/nui'
import { act, useStore } from './store'

// The see-through layer over the game. Turns the mouse into editor operations:
//   left   pick / place / drag a decoration, or orbit when it starts on nothing
//   right  orbit (a right click without moving cancels / steps back)
//   wheel  turn while placing, zoom otherwise (right button + wheel always zooms)
export default function World() {
  const { state } = useStore()
  const mode = useRef(state.mode)
  mode.current = state.mode
  const button = useRef<{ which: number; x: number; y: number; moved: boolean; orbit: boolean } | null>(null)
  const pending = useRef<{ x: number; y: number; dx: number; dy: number } | null>(null)
  const sending = useRef(false)
  const [over, setOver] = useState(false)

  // One message in flight at a time, always the newest position.
  const flush = async () => {
    if (sending.current || !pending.current) return
    sending.current = true
    const p = pending.current
    pending.current = null
    await ed('mouse', { x: p.x / window.innerWidth, y: p.y / window.innerHeight })
    const b = button.current
    if (b?.orbit) {
      if (p.dx || p.dy) await ed('orbit', { dx: p.dx, dy: p.dy })
    } else if (b?.which === 0) {
      await ed('drag')
    } else if (mode.current === 'idle') {
      const res = await ed('hover')
      setOver(!!res.over)
    }
    sending.current = false
    if (pending.current) requestAnimationFrame(flush)
  }

  useEffect(() => {
    const move = (e: MouseEvent) => {
      const b = button.current
      const target = e.target as HTMLElement
      if (!b && !target.dataset?.world) return
      let dx = 0, dy = 0
      if (b) {
        dx = e.clientX - b.x
        dy = e.clientY - b.y
        if (!b.moved && Math.abs(dx) + Math.abs(dy) < 4) return
        b.moved = true
        b.x = e.clientX
        b.y = e.clientY
      }
      const old = pending.current
      pending.current = { x: e.clientX, y: e.clientY, dx: (old?.dx ?? 0) + dx, dy: (old?.dy ?? 0) + dy }
      requestAnimationFrame(flush)
    }
    const up = (e: MouseEvent) => {
      const b = button.current
      if (!b || e.button !== b.which) return
      button.current = null
      if (b.which === 0 && !b.orbit) ed('up')
      if (b.which === 2 && !b.moved && mode.current !== 'idle') act('cancel')
    }
    window.addEventListener('mousemove', move)
    window.addEventListener('mouseup', up)
    return () => {
      window.removeEventListener('mousemove', move)
      window.removeEventListener('mouseup', up)
    }
  }, [])

  return (
    <div
      data-world="1"
      className={cn('absolute inset-0', state.mode === 'place' || state.mode === 'string' ? (state.bad ? 'cursor-not-allowed' : 'cursor-crosshair') : state.mode === 'drag' ? 'cursor-grabbing' : over ? 'cursor-pointer' : 'cursor-grab')}
      onContextMenu={(e) => e.preventDefault()}
      onMouseDown={async (e) => {
        if (button.current || (e.button !== 0 && e.button !== 2)) return
        ;(document.activeElement as HTMLElement | null)?.blur?.()
        const b = { which: e.button, x: e.clientX, y: e.clientY, moved: false, orbit: e.button === 2 }
        button.current = b
        if (e.button !== 0) return
        const idle = mode.current === 'idle'
        await ed('mouse', { x: e.clientX / window.innerWidth, y: e.clientY / window.innerHeight })
        if (idle) {
          const res = await ed('hover')
          b.orbit = !res.over
        }
        await act('down')
        // let go before the press reached the game
        if (button.current !== b && !b.orbit) ed('up')
      }}
      onDoubleClick={() => { if (mode.current === 'string') act('finish') }}
      onWheel={(e) => {
        const dir = e.deltaY < 0 ? 1 : -1
        if (button.current?.which === 2) {
          button.current.moved = true
          ed('zoom', { dir })
        } else ed('wheel', { dir, fine: e.ctrlKey || e.altKey })
      }}
    />
  )
}
