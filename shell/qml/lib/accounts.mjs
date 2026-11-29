// Settings, Accounts (AccountsPage.qml): the rules the page checks before it
// asks nexus-account, which checks them all again. Tested with Node
// (tests/shell/accounts.test.mjs).

export const MIN_PASSWORD = 10;
const RESERVED = ["root", "nixos", "nobody", "nexus-guardian", "greeter"];

export function passwordProblem(password, again) {
  if (!password) return "Choose a password.";
  if (password.length < MIN_PASSWORD) return "Use at least " + MIN_PASSWORD + " characters: it also approves system changes.";
  if (/[\n\0]/.test(password)) return "A password cannot contain a line break.";
  if (password !== again) return "The two passwords are not the same.";
  return "";
}

export function loginProblem(login) {
  if (!login) return "Choose a login name.";
  if (!/^[a-z_][a-z0-9_-]{0,31}$/.test(login)) return "Login names use lower case letters, digits, - and _, and start with a letter.";
  if (RESERVED.includes(login)) return login + " is reserved; pick another name.";
  return "";
}

// "Ada Lovelace" -> "ada"
export function suggestLogin(fullName) {
  const first = String(fullName || "").trim().split(/\s+/)[0] || "";
  const ascii = first.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().replace(/[^a-z0-9_-]/g, "");
  return /^[a-z_]/.test(ascii) ? ascii.slice(0, 32) : "";
}

export function title(account, me) {
  const name = account.fullName || account.login;
  return account.login === me ? name + " (you)" : name;
}

// The page offers Remove for others' accounts only; the helper also keeps the first account.
export function removable(account, me) { return account.login !== me && account.login !== "guest" }

export function parse(text) {
  try { return JSON.parse(String(text || "").trim().split("\n").pop() || "{}") } catch (e) { return {} }
}

// pkexec's own exit codes: 126 the password was refused or the prompt closed, 127 not allowed.
export function refusal(code) {
  if (code === 126) return "Not changed: the password prompt was closed or the password was wrong.";
  if (code === 127) return "Not allowed: this account cannot do that.";
  return "Something went wrong (exit " + code + ").";
}

export function working(operation) {
  return ({ password: "Changing your password…", disk: "Changing the disk's password…",
            add: "Adding the account…", remove: "Removing the account…",
            tpm: "Setting up the TPM…", limits: "Setting screen time…",
            directory: "Talking to the directory…" })[operation] || "Working…";
}

// Cloud drives (nexus-cloud): the folder's name, as the script checks it.
export function driveNameOk(name) { return /^[A-Za-z][A-Za-z0-9_-]{0,29}$/.test(String(name || "")) }
// "OneDrive", or "OneDrive2" when there is one already.
export function freeDriveName(base, drives) {
  const taken = new Set((drives || []).map(d => d.name));
  if (!taken.has(base)) return base;
  for (let n = 2; ; n++) if (!taken.has(base + n)) return base + n;
}

// Fingerprint sign-in (nix/modules/fingerprint.nix): a Guardian change to turn on.
export const FINGERPRINT_PLAN = {
  description: "Use a fingerprint for the lock screen and approvals",
  changes: [{ option: "nexusos.fingerprint.enable", enabled: true }]
};
// One line of fprintd-enroll's output -> what to tell the person, or "" to show nothing.
export function enrollLine(line) {
  const l = String(line || "");
  if (/enroll-completed/.test(l)) return "Done: your fingerprint is saved.";
  if (/enroll-stage-passed/.test(l)) return "Good. Lift your finger and touch the reader again.";
  if (/enroll-retry-scan|enroll-swipe-too-short|enroll-finger-not-centered|enroll-remove-and-retry/.test(l)) return "Not quite: touch the reader again, a little differently.";
  if (/enroll-duplicate/.test(l)) return "That finger is already saved.";
  if (/No devices available/i.test(l)) return "No fingerprint reader was found on this computer.";
  if (/enroll-failed|enroll-data-full|enroll-disconnected|enroll-unknown-error/.test(l)) return "That did not work. Try again.";
  if (/Enrolling/.test(l)) return "Touch the fingerprint reader with your finger, again each time it asks.";
  return "";
}

// Screen time (nexus-screen-time): "07:00–20:00 · 2 h a day", or "" for none.
export function limitsText(limits) {
  if (!limits) return "";
  const parts = [];
  if (limits.from && limits.to) parts.push(limits.from + "–" + limits.to);
  const m = Number(limits.minutes) || 0;
  if (m > 0) parts.push((m % 60 === 0 ? (m / 60) + " h" : m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m + " min") + " a day");
  const apps = Array.isArray(limits.apps) ? limits.apps : [];
  if (apps.length) parts.push("not " + apps.join(", "));
  return parts.join(" · ");
}
// "Steam, discord" -> ["discord", "steam"]: the apps a child may not use, as nexus-screen-time checks them.
export function appList(text) {
  return [...new Set(String(text || "").toLowerCase().split(/[,\s]+/).filter(Boolean))].sort();
}
export function appsProblem(text) {
  const apps = appList(text);
  if (apps.length > 30) return "List up to 30 apps.";
  const bad = apps.find(a => !/^[a-z0-9][a-z0-9._+-]{0,79}$/.test(a));
  return bad ? bad + " is not an app's name: use names such as steam or discord." : "";
}
// What is wrong with a screen time form, or "".
export function limitsProblem(from, to, minutes) {
  const clock = /^([01]\d|2[0-3]):[0-5]\d$/;
  if ((from === "") !== (to === "")) return "Give both times, or neither.";
  if (from !== "" && (!clock.test(from) || !clock.test(to))) return "Use times like 07:30.";
  if (from !== "" && from >= to) return "The end time comes after the start time.";
  if (!/^\d{0,4}$/.test(String(minutes)) || Number(minutes) > 1440) return "The daily limit is a number of minutes, up to 1440.";
  return "";
}

// The guest account (nix/modules/guest.nix): a Guardian change, on or off.
export function guestPlan(on) {
  return { description: on ? "Add a guest account, wiped at each log out" : "Remove the guest account",
           changes: [{ option: "nexusos.guest.enable", enabled: !!on }] };
}

// Joining a company or school directory (nix/modules/directory.nix): turned on through Guardian.
export function directoryPlan(on) {
  return { description: on ? "Let this computer join a company or school directory" : "Stop joining a company or school directory",
           changes: [{ option: "nexusos.directory.enable", enabled: !!on }] };
}

// A domain as nexus-directory checks it: corp.example.com.
export function domainOk(domain) {
  const d = String(domain || "").trim().toLowerCase().replace(/\.$/, "");
  return d.length >= 3 && d.length <= 253 && /^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$/.test(d);
}

// nexus-directory status: { joined, domain }, or not turned on.
export function directoryStatus(text) {
  try {
    const s = JSON.parse(text);
    return { available: true, joined: !!s.joined, domain: typeof s.domain === "string" ? s.domain : "" };
  } catch (e) {
    return { available: false, joined: false, domain: "" };
  }
}

// Blocking adult websites for the whole computer (nix/modules/family-safe.nix): a Guardian change.
export function familySafePlan(on) {
  return { description: on ? "Block adult and malware websites for everyone on this computer" : "Stop blocking adult websites",
           changes: [{ option: "nexusos.familySafe.enable", enabled: !!on }] };
}
