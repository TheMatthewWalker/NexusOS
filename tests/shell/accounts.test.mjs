import { test } from "node:test";
import assert from "node:assert/strict";
import * as A from "./accounts.mjs";

test("passwords follow the installer's rule and must match", () => {
  assert.match(A.passwordProblem("", ""), /Choose/);
  assert.match(A.passwordProblem("short", "short"), /10 characters/);
  assert.match(A.passwordProblem("long-enough-1", "long-enough-2"), /not the same/);
  assert.equal(A.passwordProblem("long-enough-1", "long-enough-1"), "");
});

test("login names are checked and suggested from the name", () => {
  assert.equal(A.loginProblem("ada"), "");
  assert.match(A.loginProblem("Ada"), /lower case/);
  assert.match(A.loginProblem("root"), /reserved/);
  assert.equal(A.suggestLogin("Zoë Smith"), "zoe");
  assert.equal(A.suggestLogin("  "), "");
  assert.equal(A.suggestLogin("1st"), "");
});

test("you are named, never removable, and pkexec refusals are said plainly", () => {
  assert.equal(A.title({ login: "ada", fullName: "Ada" }, "ada"), "Ada (you)");
  assert.equal(A.removable({ login: "ada" }, "ada"), false);
  assert.equal(A.removable({ login: "bob" }, "ada"), true);
  assert.match(A.refusal(126), /password was wrong/);
  assert.deepEqual(A.parse('noise\n{"message":"ok"}'), { message: "ok" });
  assert.deepEqual(A.parse("not json"), {});
});

test("cloud drive folder names", () => {
  assert.ok(A.driveNameOk("OneDrive"));
  for (const bad of ["", "1x", "a b", "../x", "x".repeat(31)]) assert.ok(!A.driveNameOk(bad), bad);
  assert.equal(A.freeDriveName("OneDrive", []), "OneDrive");
  assert.equal(A.freeDriveName("OneDrive", [{ name: "OneDrive" }, { name: "OneDrive2" }]), "OneDrive3");
});

test("fingerprint set-up says what to do in plain words", () => {
  assert.deepEqual(A.FINGERPRINT_PLAN.changes, [{ option: "nexusos.fingerprint.enable", enabled: true }]);
  assert.match(A.enrollLine("Enrolling right-index-finger finger."), /Touch the fingerprint reader/);
  assert.match(A.enrollLine("Enroll result: enroll-stage-passed"), /touch the reader again/);
  assert.equal(A.enrollLine("Enroll result: enroll-completed"), "Done: your fingerprint is saved.");
  assert.match(A.enrollLine("No devices available"), /No fingerprint reader/);
  assert.equal(A.enrollLine("Using device /net/reactivated/Fprint/Device/0"), "");
});

test("screen time reads plainly and the form is checked", () => {
  assert.equal(A.limitsText(null), "");
  assert.equal(A.limitsText({ from: "07:00", to: "20:00", minutes: 120 }), "07:00–20:00 · 2 h a day");
  assert.equal(A.limitsText({ from: "", to: "", minutes: 90 }), "1 h 30 min a day");
  assert.equal(A.limitsText({ from: "", to: "", minutes: 45 }), "45 min a day");
  assert.equal(A.limitsProblem("", "", ""), "");
  assert.equal(A.limitsProblem("07:00", "20:00", "120"), "");
  assert.match(A.limitsProblem("07:00", "", ""), /both/);
  assert.match(A.limitsProblem("7am", "8pm", ""), /07:30/);
  assert.match(A.limitsProblem("20:00", "07:00", ""), /after/);
  assert.match(A.limitsProblem("", "", "lots"), /minutes/);
  assert.match(A.limitsProblem("", "", "2000"), /1440/);
});

test("the guest account is a Guardian change and never removed by hand", () => {
  assert.equal(A.removable({ login: "guest" }, "ada"), false);
  assert.deepEqual(A.guestPlan(true).changes, [{ option: "nexusos.guest.enable", enabled: true }]);
  assert.deepEqual(A.guestPlan(false).changes, [{ option: "nexusos.guest.enable", enabled: false }]);
});

test("a company directory: Guardian turns it on, the domain is checked, its status read", () => {
  assert.deepEqual(A.directoryPlan(true).changes, [{ option: "nexusos.directory.enable", enabled: true }]);
  assert.equal(A.directoryPlan(false).changes[0].enabled, false);
  for (const ok of ["corp.example.com", "Example.ORG", "ad.school.ac.uk."]) assert.ok(A.domainOk(ok), ok);
  for (const bad of ["", "corp", "-a.example.com", "a b.com", "x.com\n[sssd]", "corp.example.c0m"]) assert.ok(!A.domainOk(bad), bad);
  assert.deepEqual(A.directoryStatus('{"joined": true, "domain": "corp.example.com"}'), { available: true, joined: true, domain: "corp.example.com" });
  assert.deepEqual(A.directoryStatus(""), { available: false, joined: false, domain: "" });
  assert.equal(A.working("directory"), "Talking to the directory…");
});

test("blocking adult websites is a Guardian change", () => {
  assert.deepEqual(A.familySafePlan(true).changes, [{ option: "nexusos.familySafe.enable", enabled: true }]);
  assert.equal(A.familySafePlan(false).changes[0].enabled, false);
});

test("apps a child may not use are listed, checked and shown", () => {
  assert.deepEqual(A.appList("Steam, discord  steam"), ["discord", "steam"]);
  assert.deepEqual(A.appList(""), []);
  assert.equal(A.appsProblem("steam, com.valvesoftware.Steam"), "");
  assert.match(A.appsProblem("rm -rf /"), /is not an app's name/);
  assert.equal(A.limitsText({ from: "", to: "", minutes: 0, apps: ["steam"] }), "not steam");
  assert.equal(A.limitsText({ from: "07:00", to: "20:00", minutes: 60, apps: [] }), "07:00–20:00 · 1 h a day");
});
