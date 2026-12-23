// Puts what tools/rules/rules.js found in every module (--saved) in the build, for the Code app to
// start from: as an asset (see tools/assets/gen.js), which the module CheckedCode names.
//
//   node ship.js SAVED STUB SRC ASSETS
//
// Writes CheckedCode.elm into SRC, the sources being built, and the file into ASSETS. With no
// file SAVED, CheckedCode is STUB (elm/src's), and the Code app checks everything itself.
'use strict';
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { wireInt } = require('../assets/wire-int.js');

const [saved, stub, src, assets] = process.argv.slice(2);
const checkedCode = path.join(src, 'CheckedCode.elm');

let elm = fs.readFileSync(stub, 'utf8');
if (fs.existsSync(saved)) {
  const raw = fs.readFileSync(saved);
  const data = Buffer.concat([wireInt(raw.length), raw]);
  const sha = crypto.createHash('sha256').update(data).digest('hex');
  const list = path.join(assets, 'files.list');
  const others = fs.readFileSync(list, 'utf8').split('\n').filter(line => line && !line.startsWith('checked-code '));
  const old = fs.readFileSync(list, 'utf8').split('\n').find(line => line.startsWith('checked-code '));
  if (old && !old.endsWith(sha)) fs.rmSync(path.join(assets, old.split(' ')[1]), { force: true });
  fs.writeFileSync(path.join(assets, sha), data);
  fs.writeFileSync(list, [...others, `checked-code ${sha}`, ''].join('\n'));
  elm = `module CheckedCode exposing (modules)

{-| Written by tools/rules/ship.js.
-}

import Bytes exposing (Bytes)
import LargeData exposing (LargeData)
import Wire


modules : Maybe (LargeData Bytes)
modules =
    Just (Wire.asset "Bytes.Bytes" Wire.decodeBytes "${sha}-u-0")
`;
}
if (!fs.existsSync(checkedCode) || fs.readFileSync(checkedCode, 'utf8') !== elm) fs.writeFileSync(checkedCode, elm);
