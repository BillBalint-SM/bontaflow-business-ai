// Register guard-git.ts as a Bash PreToolUse hook in a Claude Code settings file. Safe to run again.
// Usage: register.ts SETTINGS_JSON HOOK_PATH. Keeps every other setting; an unreadable file is left untouched.
// A settings value of an unexpected type makes it crash (exit 1) without writing, as the earlier Python version did.
import { copyFileSync, existsSync, mkdirSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import { dumps, isDict, loads, readText } from "./pyjson.ts";

const [path, hook] = process.argv.slice(2);
if (path === undefined || hook === undefined) throw new Error("usage: register.ts SETTINGS_JSON HOOK_PATH");

let data: unknown;
try {
  data = existsSync(path) ? loads(readText(path).replace(/\r\n?/g, "\n")) : {};
} catch (e) {
  if (!(e instanceof SyntaxError)) throw e;
  console.error(`hook: ${path} is not valid JSON; not changed. Add the hook by hand: python3 ${hook}`);
  process.exit(1);
}
const fail = (what: string) => { throw new TypeError(`${path}: ${what} has an unexpected type`); };
if (!isDict(data)) fail("the top level");
const d = data as Record<string, unknown>;
if (!Object.hasOwn(d, "hooks")) d.hooks = {};
if (!isDict(d.hooks)) fail("hooks");
const hooks = d.hooks as Record<string, unknown>;
if (!Object.hasOwn(hooks, "PreToolUse")) hooks.PreToolUse = [];
const entries = hooks.PreToolUse;

// Python's `x in y` and iteration, item by item, so a bad item crashes only where Python's any() would reach it.
const contains = (hay: unknown) =>
  Array.isArray(hay) ? hay.some((x) => x === hook)
  : typeof hay === "string" ? hay.includes(hook)
  : isDict(hay) ? Object.hasOwn(hay, hook)
  : fail("args");
const items = (v: unknown, what: string): unknown[] => {
  if (Array.isArray(v)) return v;
  if ((typeof v === "string" && v === "") || (isDict(v) && !Object.keys(v).length)) return [];
  return fail(what); // a non-empty string or object yields items that are not objects
};
const found = () => {
  for (const e of items(entries, "PreToolUse")) {
    if (!isDict(e)) fail("a PreToolUse entry");
    for (const h of items(Object.hasOwn(e, "hooks") ? e.hooks : [], "hooks")) {
      if (!isDict(h)) fail("a hook");
      if (contains(Object.hasOwn(h, "args") ? h.args : [])) return true;
    }
  }
  return false;
};
if (found()) {
  console.log(`hook: already in ${path}`);
  process.exit(0);
}
if (existsSync(path)) copyFileSync(path, path + ".bak");
if (!Array.isArray(entries)) fail("PreToolUse");
(entries as unknown[]).push({ matcher: "Bash", hooks: [{ type: "command", command: "python3", args: [hook], onFailure: "block" }] });
mkdirSync(dirname(path), { recursive: true });
writeFileSync(path, dumps(data) + "\n");
console.log(`hook: added to ${path}`);
