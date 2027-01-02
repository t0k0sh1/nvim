#!/usr/bin/env node
// Runs gradle-language-server over stdio. The server only connects to a named
// pipe passed as its first argument, while Neovim talks to it over stdio.
import { spawn } from "node:child_process";
import { mkdtempSync, rmSync } from "node:fs";
import { createServer } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";

const [serverCommand] = process.argv.slice(2);
if (!serverCommand) {
  console.error("usage: gradle-language-server.mjs <server command>");
  process.exit(2);
}

const directory = mkdtempSync(join(tmpdir(), "gradle-ls-"));
process.on("exit", () => rmSync(directory, { recursive: true, force: true }));

const fail = (error) => {
  console.error(`gradle-language-server: ${error.message}`);
  process.exit(1);
};

const pipe = join(directory, "lsp.sock");
const listener = createServer((socket) => {
  listener.close();
  socket.on("error", fail);
  process.stdin.pipe(socket);
  socket.pipe(process.stdout);
});
listener.on("error", fail);
listener.listen(pipe, () => {
  const server = spawn(serverCommand, [pipe], { stdio: ["ignore", process.stderr, process.stderr] });
  server.on("error", fail);
  server.on("exit", (code) => process.exit(code ?? 1));
  process.stdin.on("end", () => server.kill());
  for (const signal of ["SIGINT", "SIGTERM", "SIGHUP"]) {
    process.on(signal, () => server.kill());
  }
});
