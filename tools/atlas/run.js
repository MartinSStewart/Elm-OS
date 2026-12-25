// `make atlas`: runs AtlasPng.elm (compiled to JS) and writes the atlas it makes as a PNG.
//
//   node tools/atlas/run.js <atlas.js> <out.png>
'use strict';
const fs = require('fs');
const zlib = require('zlib');

const [js, out] = process.argv.slice(2);
const W = 2048, H = 6144;

function crc32(buf) {
  let c = ~0;
  for (const b of buf) {
    c ^= b;
    for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  }
  return ~c >>> 0;
}

function chunk(kind, data) {
  const head = Buffer.alloc(4);
  head.writeUInt32BE(data.length);
  const body = Buffer.concat([Buffer.from(kind, 'ascii'), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body));
  return Buffer.concat([head, body, crc]);
}

const app = require(require('path').resolve(js)).Elm.AtlasPng.init();
app.ports.writes.subscribe(function (writes) {
  const atlas = Buffer.alloc(W * H * 4);
  for (const w of writes) {
    const rows = w.pixels.length / w.width / 4;
    for (let y = 0; y < rows; y++) {
      for (let x = 0; x < w.width; x++) {
        if (w.left + x < W && w.top + y < H) {
          for (let i = 0; i < 4; i++) atlas[((w.top + y) * W + w.left + x) * 4 + i] = w.pixels[(y * w.width + x) * 4 + i];
        }
      }
    }
  }
  const raw = Buffer.alloc((W * 4 + 1) * H);
  for (let y = 0; y < H; y++) atlas.copy(raw, y * (W * 4 + 1) + 1, y * W * 4, (y + 1) * W * 4);
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(W, 0);
  ihdr.writeUInt32BE(H, 4);
  ihdr[8] = 8; // bit depth
  ihdr[9] = 6; // RGBA
  fs.writeFileSync(out, Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', zlib.deflateSync(raw)),
    chunk('IEND', Buffer.alloc(0)),
  ]));
});
