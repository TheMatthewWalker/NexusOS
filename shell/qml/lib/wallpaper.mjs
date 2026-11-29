// The desktop background (Wallpaper.qml) and its picker (Settings, Desktop).
// "auto" shows the picture chosen with "Use as wallpaper" when there is one, else the stars;
// the others are drawn here, so they cost no files and fit any screen.

export const BUILT_IN = [
  { name: "stars", label: "Stars", stops: ["#0B0F24", "#06081A", "#020309"], centre: [0.5, 0.45], stars: true },
  { name: "aurora", label: "Aurora", stops: ["#0E3B43", "#0A1D33", "#050914"], centre: [0.3, 0.2], stars: true },
  { name: "dusk", label: "Dusk", stops: ["#5A2A4F", "#24163A", "#0B0A1A"], centre: [0.5, 1.0], stars: true },
  { name: "ember", label: "Ember", stops: ["#5B2A12", "#2A120E", "#0D0707"], centre: [0.75, 0.85], stars: false },
  { name: "mist", label: "Mist", stops: ["#DCE3EE", "#B7C3D6", "#8C9AB3"], centre: [0.5, 0.3], stars: false },
  { name: "meadow", label: "Meadow", stops: ["#3E6B48", "#1F3B2C", "#0C1A13"], centre: [0.4, 0.9], stars: false },
];

export const FITS = [
  { value: "crop", label: "Fill" },
  { value: "fit", label: "Fit" },
  { value: "centre", label: "Centre" },
];

export function find(name) {
  return BUILT_IN.find(b => b.name === name) || null;
}

// Which background to show: "picture" or a built-in's name.
export function shown(choice, havePicture) {
  if (choice === "auto" || !choice) return havePicture ? "picture" : "stars";
  if (choice === "picture") return havePicture ? "picture" : "stars";
  return find(choice) ? choice : "stars";
}

// QtQuick Image.fillMode for a fit: PreserveAspectCrop 2, PreserveAspectFit 1, Pad 6.
export function fillMode(fit) {
  return ({ crop: 2, fit: 1, centre: 6 })[fit] ?? 2;
}

const PICTURE = /\.(jpe?g|png|webp|bmp|gif|svg)$/i;

// `find` output (one path per line) as the pictures to offer, newest first when given
// "seconds path" lines, at most `limit`, never hidden folders.
export function pictures(text, limit = 24) {
  const out = [];
  for (const line of String(text || "").split("\n")) {
    const m = line.match(/^(\d+(?:\.\d+)?) (.+)$/);
    const path = m ? m[2] : line.trim();
    if (!path || !path.startsWith("/") || !PICTURE.test(path) || /\/\./.test(path)) continue;
    out.push({ path, at: m ? Number(m[1]) : 0 });
  }
  out.sort((a, b) => b.at - a.at);
  return out.slice(0, limit).map(p => p.path);
}

// Paint a built-in onto a 2D canvas context. The star field is the same on every boot.
export function paint(ctx, w, h, name) {
  const b = find(name) || BUILT_IN[0];
  const g = ctx.createRadialGradient(w * b.centre[0], h * b.centre[1], 0, w * b.centre[0], h * b.centre[1], Math.max(w, h) * 0.85);
  g.addColorStop(0, b.stops[0]);
  g.addColorStop(0.55, b.stops[1]);
  g.addColorStop(1, b.stops[2]);
  ctx.fillStyle = g;
  ctx.fillRect(0, 0, w, h);
  if (!b.stars) return;
  let seed = 1234567;
  const rand = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296 };
  const count = Math.round(w * h / 2600);
  for (let i = 0; i < count; i++) {
    const x = rand() * w, y = rand() * h, r = (rand() < 0.92 ? 0.6 : 1.2) * Math.max(0.4, Math.min(1, w / 400));
    const a = 0.25 + rand() * 0.55;
    ctx.fillStyle = `rgba(${200 + rand() * 40}, ${210 + rand() * 30}, 255, ${a})`;
    ctx.beginPath();
    ctx.arc(x, y, r, 0, Math.PI * 2);
    ctx.fill();
  }
}
