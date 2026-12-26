// tools/rules: Elm OS's own code rules (elm/src/Rules), run by node over Elm OS's code.
//
//   node rules.js ELMJS SRC [--tests=DIR] [--fix] [--json] [--saved=FILE] [--only-save]
//       check every module in SRC (elm/src) but the frozen ones in Evergreen, which nothing else
//       imports; list the errors, exit 1 if there are any. --fix writes what the rules can fix
//       first. --json lists the errors as JSON.
//       --tests also checks the tests in DIR (elm/tests), with the rules that need no types, and
//       counts what they use as used. Those aren't fixed or saved.
//       --saved keeps what was found in each module in FILE, and starts from what is in it, so
//       only the modules that changed, and those that import something that changed, are checked
//       again. The build puts it in the program too (tools/rules/ship.js), and it is the same
//       whatever it started from. --only-save lists no errors. With type errors FILE stays as it was.
//
// ELMJS is the compiled tools/rules/cli/RulesCli.elm.
'use strict';
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const [elmJs, src, ...options] = process.argv.slice(2);
const maxRounds = 10;
const onlySave = options.includes('--only-save');
const savedFile = (options.find(o => o.startsWith('--saved=')) || '').slice('--saved='.length);

const testsDir = (options.find(o => o.startsWith('--tests=')) || '').slice('--tests='.length);
const tests = new Map();
if (testsDir) {
  for (const name of fs.readdirSync(testsDir).sort().filter(n => n.endsWith('.elm'))) {
    const file = path.join(testsDir, name);
    tests.set(name.slice(0, -4), { file, text: fs.readFileSync(file, 'utf8') });
  }
}

const modules = new Map();
(function find(dir) {
  for (const name of fs.readdirSync(dir).sort()) {
    const file = path.join(dir, name);
    if (fs.statSync(file).isDirectory()) {
      if (name !== 'Evergreen') find(file);
    } else if (name.endsWith('.elm')) {
      const module = path.relative(src, file).slice(0, -4).split(path.sep).join('.');
      modules.set(module, { name: module, file, text: fs.readFileSync(file, 'utf8') });
    }
  }
})(src);

const importsOf = module =>
  [...module.text.matchAll(/^import\s+([A-Z][\w.]*)/gm)].map(m => modules.get(m[1])).filter(m => m);

// Each module after the ones it imports.
const order = [];
const seen = new Set();
(function visit(list) {
  for (const module of list) {
    if (seen.has(module)) continue;
    seen.add(module);
    visit(importsOf(module));
    order.push(module);
  }
})([...modules.values()]);

const warn = console.warn;
console.warn = () => {};
const { Elm } = require(path.resolve(elmJs));
console.warn = warn;
const app = Elm.RulesCli.init();
let answered;
app.ports.fromElm.subscribe(answer => answered(answer));
app.ports.saveToFile.subscribe(bytes => answered(bytes));
const ask = async (command, port = app.ports.toElm) => {
  const answer = await new Promise(resolve => {
    answered = resolve;
    // On an empty stack, as the checker goes deep.
    setImmediate(() => port.send(command));
  });
  if (answer.error) throw new Error(answer.error);
  return answer;
};

const show = (module, title, { row, column, message }) =>
  console.error(`-- ${title} -- ${module.file}:${row}:${column}\n\n${message}\n`);

// The modules with type errors, and those that import them, which can't be checked.
const broken = new Set();
let unchecked = 0;

// Adds what changed, and the modules that import something whose interface changed.
async function addAll(changed, gone) {
  const again = new Set();
  for (const module of order) {
    const importsChanged = importsOf(module).some(m => again.has(m)) || gone.some(name => module.text.includes(`import ${name}`));
    if (!changed.has(module) && !importsChanged) continue;
    if (importsOf(module).some(m => broken.has(m))) {
      broken.add(module);
      unchecked++;
      continue;
    }
    const { problems, interfaceChanged } = await ask({ command: 'add', name: module.name, text: module.text, importsChanged });
    if (interfaceChanged) again.add(module);
    if (problems.length) {
      broken.add(module);
      if (!onlySave) problems.forEach(p => show(module, p.title, p));
    }
  }
}

// What was found the last time holds only for the same checker and rules.
const checker = savedFile && crypto.createHash('sha256').update(fs.readFileSync(elmJs)).digest('hex');

// The modules that are gone since.
async function start() {
  try {
    if (!savedFile || fs.readFileSync(savedFile + '.checker', 'utf8') !== checker) return [];
  } catch (e) {
    return [];
  }
  const bytes = new Uint8Array(fs.readFileSync(savedFile));
  const names = await ask(bytes, app.ports.savedFromFile);
  return names.filter(name => !modules.has(name));
}

// Not with type errors: the next time then starts from before them.
async function save() {
  if (!savedFile || broken.size) return;
  const bytes = await ask({ command: 'save' });
  fs.mkdirSync(path.dirname(savedFile), { recursive: true });
  fs.rmSync(savedFile + '.checker', { force: true });
  fs.writeFileSync(savedFile + '.new', bytes);
  fs.renameSync(savedFile + '.new', savedFile);
  fs.writeFileSync(savedFile + '.checker', checker);
}

(async () => {
  await addAll(new Set(order), await start());
  if (onlySave) return save();
  for (const { text } of tests.values()) await ask({ command: 'addTest', text });
  let reports = await ask({ command: 'reports' });
  if (options.includes('--fix')) {
    // The modules whose fixes don't make code that checks: not tried again.
    const refused = new Set();
    for (let round = 0; round < maxRounds; round++) {
      const fixable = [...new Set(reports.filter(r => r.fixable && !tests.has(r.module)).map(r => r.module))].filter(m => !refused.has(m));
      if (!fixable.length) break;
      const changed = new Set();
      for (const fixed of await ask({ command: 'fix', modules: fixable })) {
        const module = modules.get(fixed.module);
        if (fixed.problems) {
          refused.add(fixed.module);
          console.error(`The fixes for ${module.file} make code that doesn't check, so it is left as it is:\n`);
          fixed.problems.forEach(p => show(module, p.title, p));
        } else {
          module.text = fixed.text;
          fs.writeFileSync(module.file, fixed.text);
          console.log(`fixed ${module.file}`);
          changed.add(module);
        }
      }
      if (!changed.size) break;
      await addAll(changed, []);
      reports = await ask({ command: 'reports' });
    }
  }
  await save();
  if (options.includes('--json')) {
    process.stdout.write(JSON.stringify(reports, null, 1) + '\n');
  } else {
    for (const r of reports) {
      show(modules.get(r.module) || tests.get(r.module), r.rule + (r.fixable && !tests.has(r.module) ? ' (fixable)' : ''), { ...r, message: [r.message, ...r.details].join('\n\n') });
    }
    console.log(`${order.length} modules${tests.size ? ` and ${tests.size} tests` : ''} checked, ${reports.length} errors${broken.size ? `, ${broken.size - unchecked} modules don't type check, and ${unchecked} that import them weren't checked` : ''}`);
  }
  process.exitCode = reports.length || broken.size ? 1 : 0;
})();
