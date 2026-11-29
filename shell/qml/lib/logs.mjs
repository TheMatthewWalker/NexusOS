// Settings, Health: recent errors from the journal (journalctl -o json),
// grouped so a message repeated a hundred times shows once, newest first.

// What wrote it, as a person would call it: the app or service, not the unit file.
export function who(entry) {
  const unit = String(entry._SYSTEMD_USER_UNIT || entry._SYSTEMD_UNIT || "");
  const ident = String(entry.SYSLOG_IDENTIFIER || entry._COMM || "");
  let name = unit && !/^(session-\d+\.scope|init\.scope|user@\d+\.service)$/.test(unit) ? unit : ident;
  name = name.replace(/\.(service|scope|socket|timer|mount)$/, "").replace(/^app-flatpak-/, "").replace(/@\d*$/, "");
  return name || "the system";
}

// The same message with different numbers (pids, addresses, counts) is one problem.
export function shape(message) {
  return String(message).replace(/0x[0-9a-f]+/gi, "#").replace(/\d+/g, "#").replace(/\s+/g, " ").trim();
}

function text(m) {
  // journalctl gives a non-UTF-8 message as an array of bytes.
  if (Array.isArray(m)) { try { return String.fromCharCode(...m.filter(b => typeof b === "number")) } catch (e) { return "" } }
  return m == null ? "" : String(m);
}

export function parse(output, limit = 20) {
  const groups = new Map();
  for (const line of String(output || "").split("\n")) {
    if (!line.trim()) continue;
    let e;
    try { e = JSON.parse(line) } catch (err) { continue }
    const message = text(e.MESSAGE).slice(0, 400);
    if (!message) continue;
    const at = Number(e.__REALTIME_TIMESTAMP || 0) / 1000;       // microseconds to ms
    const source = who(e);
    const key = source + "\u0000" + shape(message);
    const g = groups.get(key);
    if (g) { g.count++; if (at >= g.at) { g.at = at; g.message = message } }
    else groups.set(key, { who: source, message, at, count: 1 });
  }
  return [...groups.values()].sort((a, b) => b.at - a.at).slice(0, limit);
}

// The text to copy, or to give Nexus: plain, one problem a line.
export function summary(problems) {
  return problems.map(p => `${p.who}: ${p.message}` + (p.count > 1 ? ` (${p.count} times)` : "")).join("\n");
}
