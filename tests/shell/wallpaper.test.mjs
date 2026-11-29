import { test } from "node:test";
import assert from "node:assert/strict";
import * as W from "./wallpaper.mjs";

test("auto shows a chosen picture, else the stars; unknown names fall back", () => {
  assert.equal(W.shown("auto", true), "picture");
  assert.equal(W.shown("auto", false), "stars");
  assert.equal(W.shown("", true), "picture");
  assert.equal(W.shown("dusk", true), "dusk");
  assert.equal(W.shown("nonsense", true), "stars");
  assert.equal(W.shown("picture", false), "stars");
});

test("fits are QtQuick fill modes", () => {
  assert.equal(W.fillMode("crop"), 2);
  assert.equal(W.fillMode("fit"), 1);
  assert.equal(W.fillMode("centre"), 6);
  assert.equal(W.fillMode("x"), 2);
});

test("pictures are pictures, newest first, not from hidden folders", () => {
  const text = ["100 /home/a/Pictures/old.jpg", "300 /home/a/Pictures/new.PNG", "200 /home/a/Pictures/notes.txt",
                "400 /home/a/.cache/thumb.png", "250 /home/a/Pictures/Wallpapers/hill.webp", "", "relative.png"].join("\n");
  assert.deepEqual(W.pictures(text), ["/home/a/Pictures/new.PNG", "/home/a/Pictures/Wallpapers/hill.webp", "/home/a/Pictures/old.jpg"]);
  assert.equal(W.pictures(text, 1).length, 1);
  assert.deepEqual(W.pictures(""), []);
});

test("every built-in paints and has a distinct name", () => {
  const calls = [];
  const ctx = { createRadialGradient: () => ({ addColorStop: (o, c) => calls.push(c) }), fillRect() {}, beginPath() {}, arc() {}, fill() {} };
  for (const b of W.BUILT_IN) W.paint(ctx, 64, 40, b.name);
  assert.equal(new Set(W.BUILT_IN.map(b => b.name)).size, W.BUILT_IN.length);
  assert.equal(calls.length, W.BUILT_IN.length * 3);
});
