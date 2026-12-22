// tools/new-app: makes a new Elm OS app from a template, wired into Main and UiId.
//
//   node new-app.js ELMJS SRC NAME
//
// ELMJS is the compiled tools/new-app/cli/NewAppCli.elm, SRC the folder of Elm OS's Elm
// code (elm/src) and NAME what the app is called, such as "Stop watch". The template and
// the wiring are in elm/src/Code/NewApp.elm, which the Code app on Elm OS uses too.
'use strict';
const fs = require('fs');
const path = require('path');

const [elmJs, src, name] = process.argv.slice(2);
if (!elmJs || !src || !name) {
  console.error('usage: make new-app NAME="Stop watch" (or node new-app.js ELMJS SRC NAME)');
  process.exit(2);
}

function moduleNames(dir, prefix) {
  return fs.readdirSync(dir, { withFileTypes: true }).flatMap(entry =>
    entry.isDirectory() ? moduleNames(path.join(dir, entry.name), prefix + entry.name + '.')
      : entry.name.endsWith('.elm') ? [prefix + entry.name.slice(0, -4)] : []);
}
const fileOf = module => path.join(src, ...module.split('.')) + '.elm';

// eco's JS prints "Compiled in DEV mode..." with console.warn when it loads
const warn = console.warn;
console.warn = () => {};
const { Elm } = require(path.resolve(elmJs));
console.warn = warn;

const app = Elm.NewAppCli.init();
app.ports.newAppResult.subscribe(result => {
  if (result.problem) {
    console.error(result.problem);
    process.exitCode = 1;
    return;
  }
  for (const { name, text } of result.modules) {
    const file = fileOf(name);
    const isNew = !fs.existsSync(file);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, text);
    console.log(`${isNew ? 'made' : 'changed'} ${file}`);
  }
});
app.ports.newAppRequest.send({
  name,
  main: fs.readFileSync(fileOf('Main'), 'utf8'),
  uiId: fs.readFileSync(fileOf('UiId'), 'utf8'),
  moduleNames: moduleNames(src, ''),
});
