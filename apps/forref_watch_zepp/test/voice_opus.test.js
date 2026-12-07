import assert from "node:assert/strict";
import { createRequire } from "node:module";
import test from "node:test";
import { decodeZeppOpus, frameZeppOpus, readZeppOpus } from "../utils/voice_opus.js";

const require = createRequire(import.meta.url);

function packet(code, body) {
  return Uint8Array.from([code, ...body]);
}

test("a Zepp recording splits into the Opus packets between its length headers", () => {
  const first = packet(0, [1, 2, 3, 4]);
  const second = packet(0, [9, 8]);
  const framed = frameZeppOpus([first, second]);
  framed[4] = 7;
  const read = readZeppOpus(framed);
  assert.equal(read.ok, true);
  assert.equal(read.rate, 16000);
  assert.equal(read.channels, 1);
  assert.deepEqual([...read.packets[0]], [...first]);
  assert.deepEqual([...read.packets[1]], [...second]);
  assert.equal(decodeZeppOpus(framed).reason, "codec");
  assert.equal(decodeZeppOpus(framed).packets, 2);
});

test("a truncated, empty, or malformed recording is not audio", () => {
  assert.equal(readZeppOpus(new Uint8Array(4)).reason, "framing");
  assert.equal(readZeppOpus(frameZeppOpus([packet(0, [1])]).subarray(0, 6)).reason, "framing");
  const bad = frameZeppOpus([packet(0, [1, 2])]);
  bad[3] = 50;
  assert.equal(readZeppOpus(bad).reason, "framing");
  assert.equal(readZeppOpus(frameZeppOpus([packet(1, [1, 2, 3])])).reason, "packet");
  assert.equal(readZeppOpus(frameZeppOpus([Uint8Array.from([3, 0])])).reason, "packet");
});

test("libopus turns a Zepp recording of a tone back into that tone", () => {
  const OpusScript = require("opusscript");
  const rate = 16000;
  const frame = 320;
  const codec = new OpusScript(rate, 1, OpusScript.Application.VOIP);
  const packets = [];
  for (let index = 0; index < 10; index += 1) {
    const pcm = Buffer.alloc(frame * 2);
    for (let sample = 0; sample < frame; sample += 1) {
      const time = index * frame + sample;
      const value = Math.round(Math.sin((2 * Math.PI * 440 * time) / rate) * 12000);
      pcm.writeInt16LE(value, sample * 2);
    }
    packets.push(codec.encode(pcm, frame));
  }
  const decoded = decodeZeppOpus(frameZeppOpus(packets), (packet) => codec.decode(packet));
  codec.delete();
  assert.equal(decoded.ok, true);
  assert.equal(decoded.packets, 10);
  assert.equal(decoded.rate, 16000);
  assert.ok(decoded.samples >= frame * 8);
  let energy = 0;
  const heard = decoded.pcm.subarray(decoded.samples - frame);
  for (const sample of heard) energy += sample * sample;
  assert.ok(Math.sqrt(energy / heard.length) > 1000);
});
