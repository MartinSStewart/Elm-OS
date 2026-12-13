// make test-largedata's JavaScript run: starts the compiled worker named on the command line.
const [file, name] = process.argv.slice(2);
require(require('path').resolve(file)).Elm[name].init();
