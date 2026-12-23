'use strict';

// A length as Wire.elm's encodeInt writes it: zigzagged, then 1 to 5 bytes.
function wireInt(i) {
  if (i >= 2147483648) throw new Error('2 GiB at the most');
  const n = 2 * i;
  if (n <= 215) return Buffer.from([n]);
  if (n <= 9431) return Buffer.from([216 + Math.floor((n - 216) / 256), (n - 216) % 256]);
  if (n < 65536) return Buffer.from([252, n >> 8, n & 255]);
  if (n < 16777216) return Buffer.from([253, n >> 16, (n >> 8) & 255, n & 255]);
  return Buffer.from([254, Math.floor(n / 16777216), (n >> 16) & 255, (n >> 8) & 255, n & 255]);
}

module.exports = { wireInt };
