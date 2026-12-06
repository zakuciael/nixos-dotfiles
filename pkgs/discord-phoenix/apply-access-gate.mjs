#!/usr/bin/env node
// Applies Vendicated/DiscordPhoenixPatcher's access-gate patch to a Phoenix host ELF.
import { readFileSync, writeFileSync } from "node:fs";

const patcher = process.env.DISCORD_PHOENIX_PATCHER;
const binary = process.argv[2];

if (!patcher || !binary) {
  console.error(
    "Usage: DISCORD_PHOENIX_PATCHER=<repo> node --experimental-strip-types apply-access-gate.mjs <binary>"
  );
  process.exit(1);
}

const { patchPhoenixHost } = await import(`${patcher}/src/native/host.ts`);
const bytes = readFileSync(binary);
const result = patchPhoenixHost(bytes, "x86_64");
writeFileSync(binary, bytes);
console.log(`Patched Phoenix access gate at offset ${result.offset} (${result.length} bytes)`);
