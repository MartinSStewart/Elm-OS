// Runs the migration program (host/common/src/migration.rs) under Node:
// `node -e <this> <migration.js> <snapshot> <answer>`.

const fs = require("fs");
const path = require("path");

const [program, snapshot, answer] = process.argv.slice(-3);
const app = require(path.resolve(program)).Elm.Migration.init();
app.ports.toHost.subscribe((bytes) => {
  fs.writeFileSync(answer, Buffer.from(bytes.buffer, bytes.byteOffset, bytes.byteLength));
});
app.ports.fromHost.send(new Uint8Array(fs.readFileSync(snapshot)));
