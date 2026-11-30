import { useState } from 'react'
import { counts, isNui, list, useNuiEvent } from '@/lib/nui'
import { mockOpen, mockState } from '@/lib/mock'
import type { EditorState, OpenData, Placed } from '@/lib/types'
import Editor from '@/editor/Editor'

export default function App() {
  const [data, setData] = useState<OpenData | null>(isNui ? null : mockOpen)
  const [state, setState] = useState<EditorState | null>(isNui ? null : mockState())
  const [session, setSession] = useState(0)

  useNuiEvent<OpenData>('open', (d) => {
    // Decorations of a setup left over from another model count as carried back: they're on the car until saved.
    const base = { ...counts(d.base) }
    for (const [id, n] of Object.entries(counts(d.stale))) base[id] = (base[id] ?? 0) + n
    setData({ ...d, presets: list(d.presets), stock: counts(d.stock), base })
    setSession((n) => n + 1)
  })
  useNuiEvent<EditorState>('editor', (d) => setState({ ...d, items: list<Placed>(d.items), anchors: list(d.anchors) }))
  useNuiEvent('close', () => {
    setData(null)
    setState(null)
  })

  return (
    <div className={isNui ? '' : 'min-h-full bg-[radial-gradient(ellipse_at_30%_20%,#4a515c,#0b0c0f_75%)]'}>
      {data && state && <Editor key={session} data={data} state={state} />}
    </div>
  )
}
