// tools/rules: Elm OS's own code rules (elm/src/Rules), run by node over Elm OS's code.
//
//   node rules.js ELMJS SRC [--fix] [--json]
//       check every module in SRC (elm/src) but the frozen ones in Evergreen, which nothing else
//       imports; list the errors, exit 1 if there are any. --fix writes what the rules can fix
//       first. --json lists the errors as JSON.
//
// ELMJS is the compiled tools/rules/cli/RulesCli.elm.
'use strict';
const fs = require('fs');
const path = require('path');

const [elmJs, src, ...options] = process.argv.slice(2);
const maxRounds = 10;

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
const ask = async command => {
  const answer = await new Promise(resolve => {
    answered = resolve;
    // On an empty stack, as the checker goes deep.
    setImmediate(() => app.ports.toElm.send(command));
  });
  if (answer.error) throw new Error(answer.error);
  return answer;
};

const show = (module, title, { row, column, message }) =>
  console.error(`-- ${title} -- ${module.file}:${row}:${column}\n\n${message}\n`);

// Adds what changed, and the modules that import something whose interface changed.
async function addAll(changed) {
  let broken = 0;
  const again = new Set();
  for (const module of order) {
    if (!changed.has(module) && !importsOf(module).some(m => again.has(m))) continue;
    const { problems, interfaceChanged } = await ask({ command: 'add', text: module.text });
    if (interfaceChanged) again.add(module);
    if (problems.length) {
      broken++;
      problems.forEach(p => show(module, p.title, p));
    }
  }
  return broken;
}

(async () => {
  let broken = await addAll(new Set(order));
  let reports = await ask({ command: 'reports' });
  if (options.includes('--fix')) {
    // The modules whose fixes don't make code that checks: not tried again.
    const refused = new Set();
    for (let round = 0; round < maxRounds; round++) {
      const fixable = [...new Set(reports.filter(r => r.fixable).map(r => r.module))].filter(m => !refused.has(m));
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
      broken += await addAll(changed);
      reports = await ask({ command: 'reports' });
    }
  }
  if (options.includes('--json')) {
    process.stdout.write(JSON.stringify(reports, null, 1) + '\n');
  } else {
    for (const r of reports) {
      show(modules.get(r.module), r.rule + (r.fixable ? ' (fixable)' : ''), { ...r, message: [r.message, ...r.details].join('\n\n') });
    }
    console.log(`${order.length} modules checked, ${reports.length} errors${broken ? `, ${broken} modules don't type check` : ''}`);
  }
  process.exitCode = reports.length || broken ? 1 : 0;
})();
