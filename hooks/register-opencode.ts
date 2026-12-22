// Add OpenCode deny rules so the agent cannot push, open or merge pull requests directly; `ship` does that.
// Usage: register-opencode.ts OPENCODE_JSON. Keeps every other setting, adds each rule once, at the end (the last
// matching rule wins in OpenCode). An unreadable file is left untouched; a value of an unexpected type makes it crash
// (exit 1) without writing.
import { copyFileSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
const isDict = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
// Keeps the earlier Python json.dumps(indent=2) output for non-ASCII text (\uXXXX): a settings file stays byte for byte as before (DEC-551).
// Invalid UTF-8 stops the run, as before (DEC-551): a settings file is never rewritten with replacement characters.
const readText = (path: string) => new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(path));
const dumps = (data: unknown) => JSON.stringify(data, null, 2).replace(/[\x7f-\uffff]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));

// "git * push *" also catches "git -C dir push"; it may deny a harmless command such as a commit message saying push.
const DENY = ["git push *", "git * push *", "gh pr create *", "gh pr merge *", "gh pr close *", "gh pr ready *", "glab mr create *", "glab mr new *", "glab mr merge *", "glab mr accept *",
  "glab mr close *", "glab mr reopen *", "gh repo create *",
  "gh repo delete *", "gh repo edit *", "gh release create *", "gh workflow run *"];
const path = process.argv[2];
if (path === undefined) throw new Error("usage: register-opencode.ts OPENCODE_JSON");

let data: unknown;
try {
  data = existsSync(path) ? JSON.parse(readText(path).replace(/\r\n?/g, "\n")) : { $schema: "https://opencode.ai/config.json" };
} catch (e) {
  if (!(e instanceof SyntaxError)) throw e;
  console.error(`opencode: ${path} is not plain JSON; not changed. Add shell deny rules for: ${DENY.join(", ")}`);
  process.exit(1);
}
function fail(what: string): never {
  throw new TypeError(`${path}: ${what} has an unexpected type`);
}
if (!isDict(data)) fail("the top level");
const d = data as Record<string, unknown>;
if (!Object.hasOwn(d, "permissions")) d.permissions = [];
const rules = d.permissions;
// An empty string or object passes Python's set comprehension and fails only at extend, after the .bak copy.
const emptyOther = rules === "" || (isDict(rules) && !Object.keys(rules).length);
if (!Array.isArray(rules) && !emptyOther) fail("permissions");
const get = (r: Record<string, unknown>, k: string) => (Object.hasOwn(r, k) ? r[k] : null);
const have = new Set(
  (emptyOther ? [] : (rules as unknown[])).map((r) => {
    if (!isDict(r)) fail("a permission rule");
    const x = r as Record<string, unknown>;
    const t = [get(x, "action"), get(x, "resource"), get(x, "effect")];
    if (t.some((v) => Array.isArray(v) || isDict(v))) fail("a permission value"); // unhashable in Python's set
    return JSON.stringify(t);
  }),
);
const add = DENY.filter((r) => !have.has(JSON.stringify(["shell", r, "deny"]))).map((r) => ({ action: "shell", resource: r, effect: "deny" }));
if (!add.length) {
  console.log(`opencode: rules already in ${path}`);
  process.exit(0);
}
if (existsSync(path)) copyFileSync(path, path + ".bak");
if (emptyOther) fail("permissions");
(rules as unknown[]).push(...add);
mkdirSync(dirname(path), { recursive: true });
writeFileSync(path, dumps(data) + "\n");
console.log(`opencode: ${add.length} deny rules added to ${path}`);
