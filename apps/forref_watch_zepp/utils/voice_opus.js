// Zepp recordings are 16 kHz mono Opus. Each packet is a big-endian length,
// four ignored bytes, then the Opus packet. This splits that file and, when a
// packet decoder is supplied, returns 16-bit PCM. It does not recognize speech.

export const ZEPP_OPUS_RATE = 16000;
export const ZEPP_OPUS_CHANNELS = 1;

const HEADER = 8;
const MAX_PACKET = 1275;
const MAX_PACKETS = 1500;
const MAX_BYTES = 256 * 1024;
const MAX_SAMPLES = ZEPP_OPUS_RATE * 30;

export function asVoiceBytes(input) {
  if (input instanceof Uint8Array) return input;
  if (input instanceof ArrayBuffer) return new Uint8Array(input);
  if (ArrayBuffer.isView(input)) return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
  if (typeof input === "string") {
    const out = new Uint8Array(input.length);
    for (let index = 0; index < input.length; index += 1) out[index] = input.charCodeAt(index) & 255;
    return out;
  }
  if (input && typeof input.length === "number" && typeof input[0] === "number") return Uint8Array.from(input);
  return null;
}

function u32be(bytes, pos) {
  return bytes[pos] * 16777216 + (bytes[pos + 1] << 16) + (bytes[pos + 2] << 8) + bytes[pos + 3];
}

function frameLength(bytes, index, end) {
  if (index >= end) return null;
  const first = bytes[index];
  if (first < 252) return { length: first, next: index + 1 };
  if (index + 1 >= end) return null;
  return { length: first + bytes[index + 1] * 4, next: index + 2 };
}

function validPacket(bytes) {
  const size = bytes.length;
  if (size < 1 || size > MAX_PACKET) return false;
  const code = bytes[0] & 3;
  if (code === 0) return true;
  if (code === 1) return (size - 1) % 2 === 0;
  if (code === 2) {
    const first = frameLength(bytes, 1, size);
    return !!first && first.next + first.length <= size;
  }
  if (size < 2) return false;
  const count = bytes[1] & 0x3f;
  const padding = (bytes[1] & 0x40) !== 0;
  const vbr = (bytes[1] & 0x80) !== 0;
  if (count < 1) return false;
  let index = 2;
  let pad = 0;
  if (padding) {
    for (;;) {
      if (index >= size) return false;
      const piece = bytes[index];
      index += 1;
      pad += piece === 255 ? 254 : piece;
      if (piece !== 255) break;
    }
  }
  if (index + pad > size) return false;
  const audioEnd = size - pad;
  if (!vbr) return (audioEnd - index) % count === 0;
  for (let frame = 0; frame < count - 1; frame += 1) {
    const coded = frameLength(bytes, index, audioEnd);
    if (!coded || coded.next + coded.length > audioEnd) return false;
    index = coded.next + coded.length;
  }
  return index <= audioEnd;
}

export function readZeppOpus(input) {
  const bytes = asVoiceBytes(input);
  if (!bytes || bytes.length < HEADER || bytes.length > MAX_BYTES) return { ok: false, reason: "framing" };
  const packets = [];
  let pos = 0;
  while (pos < bytes.length) {
    if (pos + HEADER > bytes.length) return { ok: false, reason: "framing" };
    const length = u32be(bytes, pos);
    if (length < 1 || length > MAX_PACKET) return { ok: false, reason: "framing" };
    const start = pos + HEADER;
    const end = start + length;
    if (end > bytes.length) return { ok: false, reason: "framing" };
    const packet = bytes.subarray(start, end);
    if (!validPacket(packet)) return { ok: false, reason: "packet" };
    packets.push(packet);
    if (packets.length > MAX_PACKETS) return { ok: false, reason: "framing" };
    pos = end;
  }
  if (!packets.length) return { ok: false, reason: "framing" };
  return { ok: true, packets, rate: ZEPP_OPUS_RATE, channels: ZEPP_OPUS_CHANNELS };
}

function samplesOf(pcm) {
  if (pcm instanceof Int16Array) return pcm;
  const bytes = asVoiceBytes(pcm);
  if (!bytes || bytes.length < 2 || bytes.length % 2 !== 0) return null;
  const samples = new Int16Array(bytes.length / 2);
  for (let index = 0; index < samples.length; index += 1) {
    const lo = bytes[index * 2];
    const hi = bytes[index * 2 + 1];
    const value = (hi << 8) | lo;
    samples[index] = value > 32767 ? value - 65536 : value;
  }
  return samples;
}

export function decodeZeppOpus(input, decodePacket) {
  const framed = readZeppOpus(input);
  if (!framed.ok) return framed;
  if (typeof decodePacket !== "function") return { ok: false, reason: "codec", packets: framed.packets.length };
  const parts = [];
  let total = 0;
  for (const packet of framed.packets) {
    let decoded;
    try { decoded = decodePacket(packet); } catch { return { ok: false, reason: "codec" }; }
    const samples = samplesOf(decoded);
    if (!samples) return { ok: false, reason: "codec" };
    total += samples.length;
    if (total > MAX_SAMPLES) return { ok: false, reason: "framing" };
    parts.push(samples);
  }
  const pcm = new Int16Array(total);
  let offset = 0;
  for (const part of parts) {
    pcm.set(part, offset);
    offset += part.length;
  }
  return { ok: true, pcm, samples: total, packets: framed.packets.length, rate: ZEPP_OPUS_RATE, channels: ZEPP_OPUS_CHANNELS };
}

export function frameZeppOpus(packets) {
  let size = 0;
  for (const packet of packets) size += HEADER + packet.length;
  const out = new Uint8Array(size);
  let pos = 0;
  for (const packet of packets) {
    const length = packet.length;
    out[pos] = (length >>> 24) & 255;
    out[pos + 1] = (length >>> 16) & 255;
    out[pos + 2] = (length >>> 8) & 255;
    out[pos + 3] = length & 255;
    out.set(packet, pos + HEADER);
    pos += HEADER + length;
  }
  return out;
}
