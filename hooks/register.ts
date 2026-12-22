// Register guard-git.ts as a Bash PreToolUse hook in a Claude Code settings file. Safe to run again.
// Usage: register.ts SETTINGS_JSON HOOK_PATH. Keeps every other setting; an unreadable file is left untouched.
// An entry of the earlier Python guard (python3 .../guard-git.py) is switched to this one in place.
// A settings value of an unexpected type makes it crash (exit 1) without writing, as the earlier Python version did.
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
const isDict = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
// Keeps the earlier Python json.dumps(indent=2) output for non-ASCII text (\uXXXX): a settings file stays byte for byte as before (DEC-551).
// Invalid UTF-8 stops the run, as before (DEC-551): a settings file is never rewritten with replacement characters.
const readText = (path: string) => new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(path));
const dumps = (data: unknown) => JSON.stringify(data, null, 2).replace(/[\x7f-\uffff]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));

const [path, hook] = process.argv.slice(2);
if (path === undefined || hook === undefined) throw new Error("usage: register.ts SETTINGS_JSON HOOK_PATH");

let data: unknown;
try {
  data = existsSync(path) ? JSON.parse(readText(path).replace(/\r\n?/g, "\n")) : {};
} catch (e) {
  if (!(e instanceof SyntaxError)) throw e;
  console.error(`hook: ${path} is not valid JSON; not changed. Add the hook by hand: node ${hook}`);
  process.exit(1);
}
function fail(what: string): never {
  throw new TypeError(`${path}: ${what} has an unexpected type`);
}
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
let replaced = 0;
for (const e of Array.isArray(entries) ? entries : []) {
  for (const h of isDict(e) && Array.isArray(e.hooks) ? e.hooks : []) {
    if (!isDict(h)) continue;
    const args = h.args;
    if (h.command === "python3" && Array.isArray(args) && args.length === 1 && /(^|\/)guard-git\.py$/.test(String(args[0]))) {
      h.command = "node";
      h.args = [hook];
      replaced++;
    }
  }
}
if (!replaced && found()) {
  console.log(`hook: already in ${path}`);
  process.exit(0);
}
if (existsSync(path)) copyFileSync(path, path + ".bak");
if (!Array.isArray(entries)) fail("PreToolUse");
if (!replaced) (entries as unknown[]).push({ matcher: "Bash", hooks: [{ type: "command", command: "node", args: [hook], onFailure: "block" }] });
mkdirSync(dirname(path), { recursive: true });
writeFileSync(path, dumps(data) + "\n");
console.log(replaced ? `hook: Python guard switched to ${hook} in ${path}` : `hook: added to ${path}`);
