// Makes the program's assets (see elm/src/WireGen/Generate.elm, "ASSETS"): runs AssetGen.elm, which
// tools/wire wrote, in Node.
//
//   node tools/assets/run.js <eco> <wire src> <elm/assets/files> <work>
//
// <work>/assets gets the build's asset files, each named by its SHA-256: the files of elm/assets/files as
// they are (so a build on the computer can make the assets again), their list (files.list, "path sha" a
// line), and the values AssetGen made. <work>/keys gets the values' keys, for tools/wire's --asset-keys.
// AssetGen is compiled in <work> (elm.json, with <wire src> and <work>/src, where AssetFiles.elm goes:
// the files as Bytes, for the asset modules).
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');

const [eco, wireSrc, filesDir, work] = process.argv.slice(2);
const assets = path.join(work, 'assets');
const fresh = path.join(work, 'assets.new');

function walk(dir, rel) {
  let out = [];
  let entries = [];
  try { entries = fs.readdirSync(path.join(dir, rel), { withFileTypes: true }); } catch (e) { return out; }
  for (const e of entries.sort((a, b) => (a.name < b.name ? -1 : 1))) {
    const r = rel ? rel + '/' + e.name : e.name;
    if (e.isDirectory()) out = out.concat(walk(dir, r));
    else if (e.isFile()) out.push(r);
  }
  return out;
}

// An Elm name for a file's path: levels.bin -> levels_bin, maps/A-1.png -> maps_A_1_png.
function elmName(rel) {
  let name = rel.replace(/[^A-Za-z0-9]/g, '_');
  name = /^[a-z]/.test(name) ? name : 'f_' + name;
  return name;
}

// A length as Wire.elm's encodeInt writes it: zigzagged, then 1 to 5 bytes.
function wireInt(i) {
  if (i >= 2147483648) throw new Error('a file of elm/assets/files is too big: 2 GiB at the most');
  const n = 2 * i;
  if (n <= 215) return Buffer.from([n]);
  if (n <= 9431) return Buffer.from([216 + Math.floor((n - 216) / 256), (n - 216) % 256]);
  if (n < 65536) return Buffer.from([252, n >> 8, n & 255]);
  if (n < 16777216) return Buffer.from([253, n >> 16, (n >> 8) & 255, n & 255]);
  return Buffer.from([254, Math.floor(n / 16777216), (n >> 16) & 255, (n >> 8) & 255, n & 255]);
}

fs.rmSync(fresh, { recursive: true, force: true });
fs.mkdirSync(fresh, { recursive: true });
fs.mkdirSync(path.join(work, 'src'), { recursive: true });

const files = walk(filesDir, '');
const names = new Map();
let list = '';
let elm = 'module AssetFiles exposing (' + (files.length ? files.map(elmName).join(', ') : 'none') + ')\n\n'
  + '{-| Written by tools/assets/run.js: the files of elm/assets/files, for the asset modules.\n-}\n\n'
  + 'import Bytes exposing (Bytes)\nimport Wire\n';
if (!files.length) elm += '\n\nnone : ()\nnone =\n    ()\n';
for (const rel of files) {
  const name = elmName(rel);
  if (names.has(name)) throw new Error('elm/assets/files: ' + rel + ' and ' + names.get(name) + ' both become AssetFiles.' + name);
  names.set(name, rel);
  // Saved as Wire.encodeBytes writes Bytes, so that an asset that is a file as it is shares its file.
  const raw = fs.readFileSync(path.join(filesDir, rel));
  const data = Buffer.concat([wireInt(raw.length), raw]);
  const sha = crypto.createHash('sha256').update(data).digest('hex');
  fs.writeFileSync(path.join(fresh, sha), data);
  list += rel + ' ' + sha + '\n';
  elm += '\n\n' + name + ' : Bytes\n' + name + ' =\n    Wire.assetFile "' + sha + '-u-0"\n';
}
fs.writeFileSync(path.join(fresh, 'files.list'), list);
const moduleFile = path.join(work, 'src', 'AssetFiles.elm');
let old = null;
try { old = fs.readFileSync(moduleFile, 'utf8'); } catch (e) {}
if (old !== elm) fs.writeFileSync(moduleFile, elm);

const elmJson = JSON.parse(fs.readFileSync(path.join(wireSrc, '..', 'elm.json'), 'utf8'));
elmJson['source-directories'] = [path.relative(work, wireSrc), 'src'];
const elmJsonText = JSON.stringify(elmJson, null, 4) + '\n';
let oldJson = null;
try { oldJson = fs.readFileSync(path.join(work, 'elm.json'), 'utf8'); } catch (e) {}
if (oldJson !== elmJsonText) fs.writeFileSync(path.join(work, 'elm.json'), elmJsonText);

execFileSync(eco, ['make', path.relative(work, path.join(wireSrc, 'AssetGen.elm')), '--output=assets.js'],
  { cwd: work, stdio: ['ignore', 'inherit', 'inherit'] });

process.env.ECO_LARGE_DATA_DIR = path.resolve(fresh);
process.env.ECO_LARGE_DATA_ASSETS = path.resolve(fresh);
const app = require(path.resolve(work, 'assets.js')).Elm.AssetGen.init();
app.ports.assetKeys.subscribe(function (keys) {
  fs.writeFileSync(path.join(work, 'keys'), keys + '\n');
  fs.rmSync(assets, { recursive: true, force: true });
  fs.renameSync(fresh, assets);
});
