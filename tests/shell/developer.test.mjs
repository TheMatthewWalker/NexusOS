import { test } from "node:test";
import assert from "node:assert/strict";
import * as D from "./developer.mjs";

test("SSH public keys are listed by file", () => {
  const k = D.keys(["== /home/ada/.ssh/id_ed25519.pub", "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIExample ada@laptop",
                    "== /home/ada/.ssh/work.pub", "not a key", "== /home/ada/.ssh/old.pub",
                    "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQ"].join("\n"));
  assert.deepEqual(k.map(x => [x.file.split("/").pop(), x.type, x.comment]), [["id_ed25519.pub", "ed25519", "ada@laptop"], ["old.pub", "rsa", ""]]);
  assert.equal(D.keys("").length, 0);
});

test("project commands and the virtual-machine change", () => {
  assert.equal(D.initCommand("rust"), "nexus-dev init rust");
  assert.equal(D.initCommand("; rm -rf /"), "");
  assert.deepEqual(D.VM_PLAN.changes, [{ option: "nexusos.developer.virtualMachines.enable", enabled: true }]);
});

test("listening ports are read from ss, own programs named, the reach said", () => {
  const out = [
    'tcp LISTEN 0 4096 127.0.0.1:5432 0.0.0.0:* users:(("postgres",pid=1234,fd=5))',
    'tcp LISTEN 0 511 *:3000 *:* users:(("node",pid=999,fd=21))',
    'tcp LISTEN 0 4096 [::1]:5432 [::]:* users:(("postgres",pid=1234,fd=6))',
    'tcp LISTEN 0 128 0.0.0.0:22 0.0.0.0:*',
    'udp UNCONN 0 0 0.0.0.0:5353 0.0.0.0:*',
    "garbage",
  ].join("\n");
  const p = D.ports(out);
  assert.deepEqual(p.map(x => x.proto + x.port), ["TCP22", "TCP3000", "UDP5353", "TCP5432"]);
  const pg = p.find(x => x.port === 5432);
  assert.deepEqual([pg.name, pg.pid, pg.onlyHere], ["postgres", 1234, true]);
  assert.equal(p.find(x => x.port === 3000).onlyHere, false);
  assert.match(D.portText(pg), /postgres \(pid 1234\) · this computer only/);
  assert.match(D.portText(p[0]), /another account or the system · other computers can connect/);
  assert.deepEqual(D.ports(""), []);
});

test("a git identity is checked before it is set", () => {
  assert.equal(D.identityProblem("Ada Lovelace", "ada@example.com"), "");
  assert.match(D.identityProblem("", "ada@example.com"), /name/);
  assert.match(D.identityProblem("Ada <x>", "ada@example.com"), /angle/);
  assert.match(D.identityProblem("Ada", "not an email"), /email/);
});

test("ports 80 and 443 for rootless containers are a Guardian change, read from the kernel", () => {
  assert.deepEqual(D.lowPortsPlan(true).changes, [{ option: "nexusos.developer.lowPorts.enable", enabled: true }]);
  assert.equal(D.lowPortsOn("80\n"), true);
  assert.equal(D.lowPortsOn("1024"), false);
  assert.equal(D.lowPortsOn(""), false);
});

test("Tailscale is a Guardian change, and its status is read", () => {
  assert.deepEqual(D.tailscalePlan(true).changes, [{ option: "nexusos.developer.tailscale.enable", enabled: true }]);
  assert.deepEqual(D.tailscaleStatus(JSON.stringify({ BackendState: "Running", Self: { HostName: "laptop", TailscaleIPs: ["100.64.0.7", "fd7a::7"] } })),
                   { state: "Running", name: "laptop", address: "100.64.0.7" });
  assert.equal(D.tailscaleStatus('{"BackendState":"NeedsLogin"}').state, "NeedsLogin");
  assert.deepEqual(D.tailscaleStatus(""), { state: "", name: "", address: "" });
});

test("containers are read from podman, with their ports", () => {
  const out = JSON.stringify([
    { Id: "aaaaaaaaaaaa1111", Names: ["nexus-postgres"], Image: "docker.io/library/postgres:17", State: "running", Status: "Up 3 hours",
      Ports: [{ host_ip: "127.0.0.1", host_port: 5432, container_port: 5432 }], Created: 200 },
    { Id: "bbbbbbbbbbbb2222", Names: ["web"], Image: "nginx", State: "exited", Status: "Exited (0) 2 days ago", Ports: null, Created: 100 },
    { Id: "not-hex", Names: ["x"] },
  ]);
  const c = D.containers(out);
  assert.equal(c.length, 2);
  assert.deepEqual([c[0].name, c[0].running, c[0].ports], ["nexus-postgres", true, ["127.0.0.1:5432→5432"]]);
  assert.equal(c[1].running, false);
  assert.equal(D.containerText(c[0]), "docker.io/library/postgres:17 · Up 3 hours · 127.0.0.1:5432→5432");
  assert.deepEqual(D.containers("nonsense"), []);
});
