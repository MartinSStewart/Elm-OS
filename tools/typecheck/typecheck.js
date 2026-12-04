// tools/typecheck: Elm OS's copy of eco's type checker (elm/src/Compiler/Checker.elm), run
// by node over Elm OS's own code and the packages it uses.
//
//   node typecheck.js ELMJS PACKAGES --package-interfaces OUT
//       check the packages elm/elm.json lists and write their interfaces to OUT, the Elm
//       module Generated.PackageInterfaces that the Code app's checker starts from
//   node typecheck.js ELMJS PACKAGES --check
//       check the packages, then every module in elm/src; list the problems, exit 1 if any
//   node typecheck.js ELMJS PACKAGES --fields [MODULE]
//       as --check, and also find the record fields each module of elm/src names, with
//       their records' types (Checker.fieldSites, the Code app's Ctrl+click on a field),
//       timing it; with MODULE, print that module's
//
// ELMJS is the compiled tools/typecheck/cli/TypeCheckCli.elm. PACKAGES is eco's package
// cache (ECO_DIR/home/.eco/0.2.0/packages).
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
    const generated = path.join(elmDir, 'src', 'Generated', 'PackageInterfaces.elm');
    const stale = !failed.length && fs.readFileSync(generated, 'utf8') !== packageInterfaces();
    if (stale) console.error(`${path.relative(process.cwd(), generated)} isn't what the packages give: run make package-interfaces`);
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
send();
