export function createScheduler() {
  let nextId = 1
  const pending = []
  return {
    schedule(fn) {
      const id = nextId
      nextId += 1
      pending.push({ id, fn })
      return id
    },
    cancel(id) {
      const index = pending.findIndex((item) => item.id === id)
      if (index >= 0) pending.splice(index, 1)
    },
    flush(count = pending.length) {
      const batch = pending.splice(0, count)
      for (const item of batch) item.fn()
    },
    get size() {
      return pending.length
    },
  }
}

export function encodeFrames(frames) {
  const parts = frames.map((frame) => {
    const packet = frame.packet
    const out = new Uint8Array(8 + packet.length)
    const view = new DataView(out.buffer)
    view.setUint32(0, packet.length, false)
    view.setUint32(4, frame.timestamp >>> 0, false)
    out.set(packet, 8)
    return out
  })
  const total = parts.reduce((sum, part) => sum + part.length, 0)
  const all = new Uint8Array(total)
  let offset = 0
  for (const part of parts) {
    all.set(part, offset)
    offset += part.length
  }
  return all
}
