// Check every wikilink in the vault: the target note or file exists and a #heading exists in it.
// Usage: node .tools/check-links.ts   (exit 1 and a list when a link is broken)
// Skips the private folder Personal and links inside code.
import { opendirSync, readFileSync, realpathSync, statSync } from "node:fs";
import { basename, dirname, join } from "node:path";

const ROOT = dirname(dirname(realpathSync(import.meta.filename)));
const PRIVATE = "Personal";
const LINK = /!?\[\[([^\]|#]*)(?:#([^\]|]*))?(?:\|[^\]]*)?\]\]/g;
const CODE = /```.*?```|`[^`\n]*`/gs;
// Python's whitespace, for \s and strip().
const WS = "\\t\\n\\v\\f\\r\\x1c-\\x20\\x85\\xa0\\u1680\\u2000-\\u200a\\u2028\\u2029\\u202f\\u205f\\u3000";
const strip = (s: string) => s.replace(new RegExp(`^[${WS}]+|[${WS}]+$`, "g"), "");
// Python's text read (universal newlines) and str.splitlines().
const read = (p: string) =>
  new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(join(ROOT, p))).replace(/\r\n?/g, "\n");
function splitlines(text: string): string[] {
  const lines = text.split(/[\n\v\f\x1c-\x1e\x85\u2028\u2029]/);
  if (lines.at(-1) === "") lines.pop();
  return lines;
}
const suffix = (name: string) => {
  const i = name.lastIndexOf(".");
  return i > 0 && i < name.length - 1 ? name.slice(i) : "";
};

function norm(h: string) { // Obsidian drops these characters when it writes a heading link
  return strip(h.replace(/[:^%#|[\]]/g, "").replace(new RegExp(`[${WS}]+`, "g"), " "));
}

// Path.rglob("*") of Python 3.14, in its order: it decides which of two same-named notes a link finds.
function rglob(): string[] {
  const list = (rel: string) => { // opendir keeps the file system's order; readdir sorts
    const out = [];
    try {
      const dir = opendirSync(join(ROOT, rel));
      for (let e; (e = dir.readSync()); ) out.push(e);
      dir.closeSync();
    } catch {
      return [];
    }
    return out;
  };
  const out = list("").map((e) => e.name);
  const stack = [""];
  while (stack.length) {
    const rel = stack.pop() as string;
    for (const e of list(rel)) {
      if (!e.isDirectory()) continue;
      const dir = join(rel, e.name);
      out.push(...list(dir).map((c) => join(dir, c.name)));
      stack.push(dir);
    }
  }
  return out;
}
const isFile = (rel: string) => {
  try {
    return statSync(join(ROOT, rel)).isFile();
  } catch {
    return false;
  }
};

const files = rglob().filter((p) => isFile(p) && !p.split("/").some((part) => part.startsWith(".")));
const notes = new Map<string, string>(); // name -> path, both "Note" (for .md) and "file.ext"
for (const p of files) {
  const name = basename(p), ext = suffix(name);
  if (!notes.has(name)) notes.set(name, p);
  if (ext === ".md" && !notes.has(name.slice(0, -3))) notes.set(name.slice(0, -3), p);
}
const heads = new Map<string, Set<string>>();

const broken: string[] = [];
for (const p of files) {
  if (suffix(basename(p)) !== ".md" || (p.split("/")[0] as string).startsWith(PRIVATE)) continue;
  const text = read(p).replace(CODE, "");
  splitlines(text).forEach((line, i) => {
    for (const m of line.matchAll(LINK)) {
      // a table cell escapes the label pipe as "\|", which leaves a trailing backslash
      const target = strip(m[1] as string).replace(/\\$/, ""), anchor = (m[2] ?? "").replace(/\\$/, "") || null;
      const t = !target ? p : notes.get(target) ?? notes.get(target.split("/").at(-1) as string);
      if (t === undefined) {
        broken.push(`${p}:${i + 1}: no note or file '${target}'`);
        continue;
      }
      if (anchor && !anchor.startsWith("^") && suffix(basename(t)) === ".md") {
        if (!heads.has(t)) heads.set(t, new Set(splitlines(read(t)).filter((l) => /^#{1,6} /.test(l)).map((l) => norm(l.replace(/^#+/, "")))));
        if (!heads.get(t)?.has(norm(anchor))) broken.push(`${p}:${i + 1}: no heading '${anchor}' in '${basename(t).slice(0, -3)}'`);
      }
    }
  });
}

console.log(broken.join("\n") || "All wikilinks resolve.");
process.exit(broken.length ? 1 : 0);
