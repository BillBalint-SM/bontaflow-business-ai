// Claude Code PreToolUse hook (Bash): an agent may not push, open, merge or close pull requests directly.
// Those actions run only through the `ship` script, whose policy and the owner's approval decide what may merge.
// Commits, fetch and pull stay free. Bad input crashes (exit 1); the hook's `onFailure: block` then blocks.
import { readFileSync } from "node:fs";

// Python's Unicode \s, \S and \b (word = letter, number or _), so the patterns match as they always have.
const SP = String.raw`[\t\n\v\f\r\x1c-\x20\x85\xa0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000]`;
// NEW_IN_NODE: letters and digits of newer Node's Unicode that Python 3.14 (Unicode 16.0) does not assign, so not \w
// there; without them Node 26 would see no word boundary where Python, and Node 22, see one.
const NEW_IN_NODE = String.raw`[\u{88f}\u{c5c}\u{cdc}\u{a7ce}-\u{a7cf}\u{a7d2}\u{a7d4}\u{a7f1}\u{10940}-\u{10959}\u{10ec5}-\u{10ec7}\u{11db0}-\u{11ddb}\u{11de0}-\u{11de9}\u{16ea0}-\u{16eb8}\u{16ebb}-\u{16ed3}\u{16ff2}-\u{16ff6}\u{187f8}-\u{187ff}\u{18d09}-\u{18d1e}\u{18d80}-\u{18df2}\u{1e6c0}-\u{1e6de}\u{1e6e0}-\u{1e6e2}\u{1e6e4}-\u{1e6e5}\u{1e6e7}-\u{1e6ed}\u{1e6f0}-\u{1e6f4}\u{1e6fe}-\u{1e6ff}\u{2b73a}-\u{2b73f}\u{2cea2}-\u{2cead}\u{323b0}-\u{33479}]`;
const W = String.raw`(?:(?!${NEW_IN_NODE})[\p{L}\p{N}_])`;
const PY: Record<string, string> = {
  "\\s": SP,
  "\\S": SP.replace("[", "[^"),
  "\\b": `(?:(?<=${W})(?!${W})|(?<!${W})(?=${W}))`,
};
const py = (source: string) => new RegExp(source.replace(/\\[sSb]/g, (m) => PY[m] as string), "u");

const BLOCKED = py(
  String.raw`\bgit\b(?:\s+(?:-[Cc]\s+\S+|--[a-z-]+(?:=\S+)?))*\s+push\b` +
    String.raw`|\bgh\s+pr\s+(?:create|merge|ready|close|reopen)\b` +
    String.raw`|\bglab\s+(?:-\S+\s+\S+\s+)*mr\s+(?:create|new|merge|accept|close|reopen)\b` +
    String.raw`|\bgh\s+(?:repo\s+(?:delete|edit|create)|release\s+create|workflow\s+run)\b`,
);

const isDict = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v);
// Python's truthiness, for `tool_input or {}`.
const truthy = (v: unknown) =>
  !(v === undefined || v === null || v === false || v === 0 || v === "" || (Array.isArray(v) && !v.length) || (isDict(v) && !Object.keys(v).length));

const event: unknown = JSON.parse(new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(0)));
if (!isDict(event)) throw new Error("event is not an object");
const input = truthy(event.tool_input) ? event.tool_input : {};
if (!isDict(input)) throw new Error("tool_input is not an object");
const cmd = Object.hasOwn(input, "command") ? input.command : "";
if (typeof cmd !== "string") throw new Error("command is not a string");
if (BLOCKED.test(cmd)) {
  console.log(
    '{"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny", ' +
      '"permissionDecisionReason": "Blocked: push, pull request, merge and repo changes run only through `ship` ' +
      "(`ship --auto` inside the policy, `ship --merge` after the owner's yes). See the vault's AGENTS.md.\"}}",
  );
}
