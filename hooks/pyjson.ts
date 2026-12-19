// JSON read and written the way the earlier Python scripts did, so a settings file is rewritten byte for byte as
// before: `json.dumps(data, indent=2)` escapes every non-ASCII character as \uXXXX, keeps integers exact and writes
// floats as Python's repr does (1.0, 1e-05, 1e+16).
import { readFileSync } from "node:fs";

declare global {
  interface JSON {
    rawJSON(text: string): unknown;
    isRawJSON(value: unknown): boolean;
    parse(text: string, reviver: (key: string, value: unknown, context: { source?: string }) => unknown): unknown;
  }
}

function pyFloat(x: number): string {
  const [mant, e] = x.toExponential().split("e") as [string, string];
  const exp = Number(e), neg = x < 0 || Object.is(x, -0), digits = mant.replace(/[-.]/g, "");
  let out: string;
  if (exp < -4 || exp >= 16) out = (digits.length > 1 ? `${digits[0]}.${digits.slice(1)}` : digits) + `e${exp < 0 ? "-" : "+"}${String(Math.abs(exp)).padStart(2, "0")}`;
  else if (exp < 0) out = `0.${"0".repeat(-exp - 1)}${digits}`;
  else out = digits.length > exp + 1 ? `${digits.slice(0, exp + 1)}.${digits.slice(exp + 1)}` : `${digits}${"0".repeat(exp + 1 - digits.length)}.0`;
  return (neg ? "-" : "") + out;
}

/** Text of a UTF-8 file; invalid UTF-8 throws, as Python's strict decoding does. */
export const readText = (path: string) =>
  new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(path));

/** Parsed JSON; numbers become raw JSON already in Python's output form. */
export function loads(text: string): unknown {
  return JSON.parse(text, (_key, value, { source }) => {
    if (typeof value !== "number" || source === undefined) return value;
    if (/^-?\d+$/.test(source)) return JSON.rawJSON(BigInt(source).toString());
    // Python wrote an overflowing float as Infinity, which is not JSON; keep the number as it was written.
    return JSON.rawJSON(Number.isFinite(value) ? pyFloat(value) : source);
  });
}

export const dumps = (data: unknown) =>
  JSON.stringify(data, null, 2).replace(/[\x7f-\uffff]/g, (c) => "\\u" + c.charCodeAt(0).toString(16).padStart(4, "0"));

export const isDict = (v: unknown): v is Record<string, unknown> => typeof v === "object" && v !== null && !Array.isArray(v) && !JSON.isRawJSON(v);
