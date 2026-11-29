// Settings, Developer (DeveloperPage.qml). Tested with Node (tests/shell/developer.test.mjs).

export const VM_PLAN = {
  description: "Turn on virtual machines (KVM, QEMU and virt-manager)",
  changes: [{ option: "nexusos.developer.virtualMachines.enable", enabled: true }]
};

// `for f in ~/.ssh/*.pub; do echo "== $f"; cat "$f"; done`: the public keys.
export function keys(text) {
  const out = [];
  let file = "";
  for (const line of String(text || "").split("\n")) {
    const f = /^== (.+\.pub)$/.exec(line);
    if (f) { file = f[1]; continue }
    const m = /^(ssh-ed25519|ssh-rsa|ecdsa-sha2-nistp\d+|sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com) (\S+)(?: (.*))?$/.exec(line.trim());
    if (m && file) out.push({ file, type: m[1].replace(/^ssh-|@openssh\.com$/g, ""), comment: m[3] || "", key: line.trim() });
  }
  return out;
}

// Ports 80 and 443 for programs that are not root (rootless containers publishing a web server).
export function lowPortsPlan(on) {
  return { description: on ? "Let containers and programs that are not root use ports 80 and 443" : "Keep ports below 1024 for the system",
           changes: [{ option: "nexusos.developer.lowPorts.enable", enabled: !!on }] };
}
// cat /proc/sys/net/ipv4/ip_unprivileged_port_start: on when 80 or lower.
export function lowPortsOn(text) { const n = parseInt(String(text || "").trim(), 10); return Number.isFinite(n) && n <= 80 }

export const LANGUAGES = ["python", "node", "rust", "go", "java", "dotnet", "c", "ml"];
export function initCommand(lang) { return LANGUAGES.includes(lang) ? "nexus-dev init " + lang : "" }

// `ss -ltnupH`: what is listening, and on which address. Only your own
// programs show their name and pid (ss sees no further without root).
export function ports(text) {
  const out = [], seen = new Set();
  for (const line of String(text || "").split("\n")) {
    const f = line.trim().split(/\s+/);
    if (f.length < 5) continue;
    const proto = f[0];
    const local = f[4];
    const m = /^(.*):(\d+)$/.exec(local);
    if (!m) continue;
    const address = m[1].replace(/^\[|\]$/g, "").replace(/%.*$/, "");
    const port = Number(m[2]);
    const who = /users:\(\("([^"]+)",pid=(\d+)/.exec(line);
    const key = proto + ":" + port + ":" + (who ? who[2] : "");
    if (seen.has(key)) continue;
    seen.add(key);
    out.push({ proto: proto === "udp" ? "UDP" : "TCP", port, address,
               onlyHere: /^(127\.|::1$|localhost$)/.test(address),
               name: who ? who[1] : "", pid: who ? Number(who[2]) : 0 });
  }
  return out.sort((a, b) => a.port - b.port || a.proto.localeCompare(b.proto));
}

// The words for a port: who has it, and who can reach it.
export function portText(p) {
  const who = p.name ? p.name + " (pid " + p.pid + ")" : "another account or the system";
  return p.proto + " " + p.port + " · " + who + " · " + (p.onlyHere ? "this computer only" : "other computers can connect");
}

// git config --global user.name / user.email, as git would accept them.
export function identityProblem(name, email) {
  if (!String(name || "").trim()) return "Type your name as it should appear in commits.";
  if (/[\n<>]/.test(String(name))) return "A name has no line breaks or angle brackets.";
  if (!/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(String(email || "").trim())) return "Type an email address, such as you@example.com.";
  return "";
}

// Tailscale (Guardian: nexusos.developer.tailscale.enable).
export function tailscalePlan(on) {
  return { description: on ? "Add Tailscale, to reach your own computers and servers from anywhere" : "Remove Tailscale",
           changes: [{ option: "nexusos.developer.tailscale.enable", enabled: !!on }] };
}
// `tailscale status --json`: { state: "Running" | "NeedsLogin" | ..., name, address }.
export function tailscaleStatus(text) {
  try {
    const s = JSON.parse(text);
    const self = s.Self || {};
    return { state: String(s.BackendState || ""), name: String(self.HostName || ""),
             address: Array.isArray(self.TailscaleIPs) && self.TailscaleIPs.length ? String(self.TailscaleIPs[0]) : "" };
  } catch (e) {
    return { state: "", name: "", address: "" };
  }
}

// `podman ps -a --format json`: your containers, newest first.
export function containers(text) {
  let list = [];
  try { list = JSON.parse(text || "[]") } catch (e) { return [] }
  if (!Array.isArray(list)) return [];
  return list.map(c => {
    const names = Array.isArray(c.Names) ? c.Names : [c.Names];
    const ports = (Array.isArray(c.Ports) ? c.Ports : []).filter(p => p && p.host_port)
      .map(p => (p.host_ip && p.host_ip !== "0.0.0.0" ? p.host_ip + ":" : "") + p.host_port + "→" + p.container_port);
    return { id: String(c.Id || "").slice(0, 12), name: String(names[0] || ""), image: String(c.Image || ""),
             running: String(c.State || "").toLowerCase() === "running", status: String(c.Status || c.State || ""),
             ports, created: Number(c.Created || 0) };
  }).filter(c => /^[0-9a-f]{12}$/.test(c.id)).sort((a, b) => b.created - a.created);
}
export function containerText(c) {
  return c.image + " · " + c.status + (c.ports.length ? " · " + c.ports.join(", ") : "");
}
