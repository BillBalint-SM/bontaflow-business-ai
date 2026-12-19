// Print a template with {{VAULT_DIR}}, {{AGENT_CMD}}, {{AGENT_DIR}}, {{BIN_DIR}} and {{NODE_DIR}} filled in.
// Usage: fill.ts TEMPLATE VAULT_DIR AGENT_CMD AGENT_DIR [BIN_DIR [NODE_DIR]]
// In a systemd unit (.service) the values sit inside Environment="...": escape \ and " for systemd's quoting and
// % for its specifiers ($ has no meaning there). In a launchd plist they sit in <string> elements: escape &, < and >.
// Other templates get the values as they are.
import { readFileSync } from "node:fs";

const [path, ...values] = process.argv.slice(2);
if (path === undefined) throw new Error("usage: fill.ts TEMPLATE VAULT_DIR AGENT_CMD AGENT_DIR [BIN_DIR [NODE_DIR]]");
const unit = path.endsWith(".service"), plist = path.endsWith(".plist");
let text = new TextDecoder("utf-8", { fatal: true, ignoreBOM: true }).decode(readFileSync(path)).replace(/\r\n?/g, "\n");
["VAULT_DIR", "AGENT_CMD", "AGENT_DIR", "BIN_DIR", "NODE_DIR"].forEach((key, i) => {
  let value = values[i];
  if (value === undefined) return;
  if (unit) value = value.replaceAll("\\", "\\\\").replaceAll('"', '\\"').replaceAll("%", "%%");
  else if (plist) value = value.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;");
  text = text.split(`{{${key}}}`).join(value); // split/join: a $ in the value stays literal
});
process.stdout.write(text);
