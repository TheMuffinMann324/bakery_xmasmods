import { useEffect, useRef } from 'react'
import type { Result } from './types'
import { mockOp } from './mock'

declare global {
  interface Window {
    GetParentResourceName?: () => string
  }
}

export const isNui = typeof window !== 'undefined' && typeof window.GetParentResourceName === 'function'
const resource = isNui ? window.GetParentResourceName!() : 'bakery_xmasmods'

// Everything the UI asks for goes through one callback: { op, ...args } (client/editor.lua, Ops).
export async function ed(op: string, args: Record<string, unknown> = {}): Promise<Result> {
  if (!isNui) return mockOp(op, args)
  try {
    const res = await fetch(`https://${resource}/ed`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ op, ...args }),
    })
    return (await res.json()) as Result
  } catch {
    return { ok: false, error: 'No response.' }
  }
}

type Handler = (data: any) => void
const handlers = new Map<string, Set<Handler>>()

if (typeof window !== 'undefined') {
  window.addEventListener('message', (event) => {
    const { action, data } = event.data ?? {}
    if (!action) return
    handlers.get(action)?.forEach((h) => h(data))
  })
}

export function useNuiEvent<T = any>(action: string, handler: (data: T) => void) {
  const saved = useRef(handler)
  saved.current = handler
  useEffect(() => {
    const fn: Handler = (d) => saved.current(d)
    if (!handlers.has(action)) handlers.set(action, new Set())
    handlers.get(action)!.add(fn)
    return () => {
      handlers.get(action)?.delete(fn)
    }
  }, [action])
}

/** Lua sends an empty table as [] or {}: always get a list. */
export function list<T>(v: T[] | Record<string, T> | null | undefined): T[] {
  return Array.isArray(v) ? v : v ? Object.values(v) : []
}

export function counts(v: unknown): Record<string, number> {
  return v && !Array.isArray(v) ? (v as Record<string, number>) : {}
}
