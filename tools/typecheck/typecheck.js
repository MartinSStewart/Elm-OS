// tools/typecheck: Elm OS's copy of eco's type checker (elm/src/Compiler/Checker.elm), run
// by node over Elm OS's own code and the packages it uses.
//
//   node typecheck.js ELMJS PACKAGES --package-interfaces OUT
//       check the packages elm/elm.json lists and write their interfaces to OUT, the Elm
//       module Generated.PackageInterfaces that the Code app's checker starts from, and
//       PackageSources.elm next to it, the modules the interpreter of the Code app's Msgs tab runs
//   node typecheck.js ELMJS PACKAGES --check
//       check the packages, then every module in elm/src; list the problems, exit 1 if any.
//       Also fails if elm/elm.json lists a package no module uses
//   node typecheck.js ELMJS PACKAGES --fields [MODULE]
//       as --check, and also find the record fields each module of elm/src names, with
//       their records' types (Checker.fieldSites, the Code app's Ctrl+click on a field),
//       timing it; with MODULE, print that module's
//
// ELMJS is the compiled tools/typecheck/cli/TypeCheckCli.elm. PACKAGES is eco's package
// cache (ECO_DIR/home/.eco/0.3.0/packages).
'use strict';
const fs = require('fs');
const path = require('path');

const [elmJs, packagesDir, mode, out] = process.argv.slice(2);
const elmDir = path.join(__dirname, '..', '..', 'elm');
const elmJson = JSON.parse(fs.readFileSync(path.join(elmDir, 'elm.json'), 'utf8'));
const deps = Object.assign({}, elmJson.dependencies.direct, elmJson.dependencies.indirect);

function moduleNames(dir, base, acc) {
  for (const name of fs.readdirSync(dir).sort()) {
    const full = path.join(dir, name);
    if (fs.statSync(full).isDirectory()) moduleNames(full, base, acc);
    else if (name.endsWith('.elm')) acc.push(path.relative(base, full).slice(0, -4).split(path.sep).join('.'));
  }
  return acc;
}
const importsOf = source => [...source.matchAll(/^import\s+([A-Z][\w.]*)/gm)].map(m => m[1]);

// Each package after the packages it depends on, and in each one its modules after the
// modules they import.
const packages = [];
const seen = new Set();
function addPackage(name) {
  if (seen.has(name)) return;
  seen.add(name);
  const dir = path.join(packagesDir, name, deps[name]);
  const json = JSON.parse(fs.readFileSync(path.join(dir, 'elm.json'), 'utf8'));
  for (const dep of Object.keys(json.dependencies)) addPackage(dep);
  packages.push({ name, dir });
}
Object.keys(deps).sort().forEach(addPackage);

function inOrder(modules) {
  const byName = new Map(modules.map(m => [m.name, m]));
  const order = [];
  const done = new Set();
  const visit = m => {
    if (done.has(m.name)) return;
    done.add(m.name);
    for (const i of importsOf(m.source)) if (byName.has(i)) visit(byName.get(i));
    order.push(m);
  };
  modules.forEach(visit);
  return order;
}

let order = [];
for (const { name, dir } of packages) {
  const [author, project] = name.split('/');
  const src = path.join(dir, 'src');
  const modules = moduleNames(src, src, [])
    .filter(m => !m.startsWith('Elm.Kernel.') && !m.startsWith('Eco.Kernel.'))
    .map(m => ({ name: m, author, project, package: name, source: fs.readFileSync(path.join(src, ...m.split('.')) + '.elm', 'utf8') }));
  order = order.concat(inOrder(modules));
}
if (mode === '--check' || mode === '--fields') {
  const src = path.join(elmDir, 'src');
  const modules = moduleNames(src, src, [])
    .map(m => ({ name: m, author: '', project: '', package: '', file: path.join('elm', 'src', ...m.split('.')) + '.elm', source: fs.readFileSync(path.join(src, ...m.split('.')) + '.elm', 'utf8') }));
  order = order.concat(inOrder(modules));
} else if (mode !== '--package-interfaces') {
  console.error('usage: node typecheck.js ELMJS PACKAGES (--package-interfaces OUT | --check | --fields [MODULE])');
  process.exit(2);
}

// A package elm.json lists as used that no module imports would be downloaded for nothing.
if (mode === '--check') {
  const importedIn = dir => new Set(moduleNames(dir, dir, []).flatMap(m => importsOf(fs.readFileSync(path.join(dir, ...m.split('.')) + '.elm', 'utf8'))));
  const imported = importedIn(path.join(elmDir, 'src'));
  // elm/core has the modules every module imports by itself.
  const unused = Object.keys(elmJson.dependencies.direct)
    .filter(name => name !== 'elm/core' && !order.some(m => m.package === name && imported.has(m.name)));
  for (const name of unused) console.error(`elm/elm.json: no module in elm/src imports anything from ${name}: remove it, or move it to "indirect" if another package needs it`);
  if (unused.length) process.exit(1);
}

const warn = console.warn;
console.warn = () => {};
const { Elm } = require(path.resolve(elmJs));
console.warn = warn;
const app = Elm.TypeCheckCli.init();
const results = [];
let next = 0;
let started = 0;
app.ports.checked.subscribe(result => {
  results.push({ module: order[next], ms: Number(process.hrtime.bigint() - started) / 1e6, result });
  next++;
  send();
});
function send() {
  if (next < order.length) {
    const m = order[next];
    started = process.hrtime.bigint();
    setImmediate(() => app.ports.check.send({ author: m.author, project: m.project, source: m.source, fields: mode === '--fields' && !m.package }));
  } else {
    finish();
  }
}

function elmString(s) {
  return '"' + s.replace(/\\/g, '\\\\').replace(/"/g, '\\"') + '"';
}

function finish() {
  const failed = results.filter(r => r.result.error || r.result.problems.length);
  for (const { module, result } of failed) {
    const where = module.file || `${module.package} ${module.name}`;
    if (result.error) console.error(`${where}: ${result.error}`);
    for (const p of result.problems) {
      console.error(`-- ${p.title} -- ${where}:${p.region[0]}:${p.region[1]}\n\n${p.message}\n`);
    }
  }
  if (mode === '--package-interfaces') {
    if (failed.length) process.exit(1);
    fs.writeFileSync(out, packageInterfaces());
    fs.writeFileSync(path.join(path.dirname(out), 'PackageSources.elm'), packageSources());
  } else {
    const local = results.filter(r => !r.module.package);
    const ms = local.reduce((a, r) => a + r.ms, 0);
    const slowest = local.slice().sort((a, b) => b.ms - a.ms).slice(0, 3).map(r => `${r.module.name} ${Math.round(r.ms)} ms`).join(', ');
    if (mode === '--fields') {
      const sites = local.reduce((a, r) => a + (r.result.fields || []).length, 0);
      console.log(`fields: ${sites} in elm/src`);
      const shown = local.find(r => r.module.name === out);
      if (shown) for (const f of shown.result.fields) console.log(`${f.at[0]}:${f.at[1]} ${f.field} ${f.aliases.join(' ')} {${f.fields.join(',')}}${f.closed ? '' : ' open'}`);
    }
    console.log(`checked ${results.length} modules (${local.length} in elm/src, ${(ms / 1000).toFixed(1)} s; slowest ${slowest}), ${failed.length} with problems`);
    let stale = false;
    if (!failed.length) {
      for (const [file, text] of [['PackageInterfaces.elm', packageInterfaces()], ['PackageSources.elm', packageSources()]]) {
        const generated = path.join(elmDir, 'src', 'Generated', file);
        if (fs.readFileSync(generated, 'utf8') === text) continue;
        stale = true;
        console.error(`${path.relative(process.cwd(), generated)} isn't what the packages give: run make package-interfaces`);
      }
    }
    if (failed.length || stale) process.exit(1);
  }
}

function packageInterfaces() {
  const entries = results.filter(r => r.module.package).map(({ module, result }) => `( ${elmString(module.name)}, ${elmString(result.interface)} )`);
  return [
    'module Generated.PackageInterfaces exposing (interfaces)',
    '',
    '{-| Generated by `make package-interfaces` (tools/typecheck/typecheck.js): the interface of',
    'every module of the packages elm/elm.json lists, as Compiler.Checker.encodeInterface',
    'writes it, in base 64, by module name. The Code app\'s type checker (TypeCheck.elm) starts',
    'from these, as Elm OS has no package sources. Do not edit.',
    '-}',
    '',
    '',
    'interfaces : List ( String, String )',
    'interfaces =',
    '    [ ' + entries.join('\n    , '),
    '    ]',
    '',
  ].join('\n');
}

// The package modules the interpreter of the Code app's Msgs tab runs as they are. It has its own Elm code
// (elm/src/Interpreter/Shims.elm) in place of those that are mostly kernel code. A module that
// is in neither is one it can't run.
const INTERPRETED = {
  'elm/core': ['Basics', 'Bitwise', 'Char', 'Debug', 'Dict', 'List', 'Maybe', 'Result', 'Set', 'String', 'Tuple'],
  'elm/bytes': ['Bytes'],
  'elm/parser': ['Parser', 'Parser.Advanced'],
  'elm/time': ['Time'],
  'eco/system': ['Interned'],
  'ianmackenzie/elm-units': ['Quantity', 'Pixels', 'Duration', 'Length', 'Constants'],
  'justinmimbs/date': ['Date', 'Pattern'],
  'rtfeldman/elm-hex': ['Hex'],
};

// Comments can be inside comments.
function withoutDocComments(source) {
  let kept = '';
  let rest = source;
  for (;;) {
    const start = rest.search(/^\{-\|/m);
    if (start < 0) return kept + rest;
    let i = start + 3;
    for (let depth = 1; depth > 0;) {
      if (rest.startsWith('{-', i)) { depth++; i += 2; }
      else if (rest.startsWith('-}', i)) { depth--; i += 2; }
      else i++;
    }
    kept += rest.slice(0, start);
    rest = rest.slice(i).replace(/^\n/, '');
  }
}

function packageSources() {
  const sources = Object.entries(INTERPRETED).flatMap(([name, modules]) => modules.map(module => {
    const text = order.find(m => m.package === name && m.name === module).source.replace(/\r/g, '');
    return { module, text: withoutDocComments(text).replace(/\n{4,}/g, '\n\n\n') };
  }));
  const nameOf = module => module[0].toLowerCase() + module.slice(1).replace(/\./g, '') + 'Source';
  const quoted = text => '"""' + text.replace(/\\/g, '\\\\').replace(/"""/g, '\\"\\"\\"') + '"""';
  return `module Generated.PackageSources exposing (source)

{-| Generated by \`make package-interfaces\` (tools/typecheck/typecheck.js): the text of the package
modules the interpreter of the Code app's Msgs tab runs, without their doc comments. Do not edit.
-}


source : String -> Maybe String
source name =
    case name of
${sources.map(({ module }) => `        "${module}" ->\n            Just ${nameOf(module)}\n`).join('\n')}
        _ ->
            Nothing
${sources.map(({ module, text }) => `\n\n${nameOf(module)} : String\n${nameOf(module)} =\n    ${quoted(text)}\n`).join('')}`;
}
send();
