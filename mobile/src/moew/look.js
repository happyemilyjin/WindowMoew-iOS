/* eslint-disable no-unused-vars */
/* global Image, document */
// Shared by the card cat (catHtml) and the walking cat (naughty.html); genNaughty.js
// inlines it at the /*LOOK*/ placeholder. Mirrors CatLook in ios/Shared/MoewView.swift.
//
// Each pose ships as an eyeless body, a feathered head layer and its geometry
// (sprites/look.json). moewBuildLook draws them back together with the head scaled
// up from the neck and big empty eyes drawn on top, so head and eye size can change.
//
// The breeds are the white cat with its fur recoloured: a coat colour plus a pattern
// (calico patches, colour points, tabby stripes, rex waves or ticking). Keep
// MOEW_BREEDS and moewRecolor in step with CatBreeds in MoewView.swift.
const MOEW_BREEDS = {
  calico: {
    coat: [0xd6cdc2, 0xffffff],
    kind: 'patches',
    a: 0xe3892f,
    b: 0x2e2622,
  },
  ragdoll: {
    coat: [0xd3c2aa, 0xfaf4ea],
    kind: 'points',
    a: 0x7a5a46,
    mask: 0.85,
    paws: 0,
    mitts: 1,
  },
  shorthair: {
    coat: [0x868d96, 0xd3d8dd],
    kind: 'tabby',
    classic: 1,
    a: 0x1f2226,
    light: 0.75,
  },
  exotic: {
    coat: [0xd99a55, 0xfbdcaa],
    kind: 'tabby',
    a: 0xb5622a,
    soft: 0.38,
    light: 0.55,
    plush: 1,
  },
  tonkinese: {
    coat: [0x93704f, 0xd8b48e],
    kind: 'points',
    a: 0x4e3627,
    mask: 0.6,
    paws: 0.5,
  },
  rex: {
    coat: [0x8e8290, 0xdcd2da],
    kind: 'waves',
    a: 0x6a5d6e,
  },
  siamese: {
    coat: [0xd9c7ab, 0xfbf3e2],
    kind: 'points',
    a: 0x3a2a21,
    mask: 1,
    paws: 0.9,
  },
  abyssinian: {
    coat: [0xa65a2c, 0xe7a465],
    kind: 'ticked',
    a: 0x5a2c12,
    light: 0.45,
  },
};
const MOEW_SKINS = ['black', 'white'].concat(Object.keys(MOEW_BREEDS));

function moewHash(i, j) {
  const s = Math.sin(i * 127.1 + j * 311.7) * 43758.5453;
  return s - Math.floor(s);
}
function moewNoise(x, y) {
  const i = Math.floor(x),
    j = Math.floor(y);
  const fx = x - i,
    fy = y - j;
  const u = fx * fx * (3 - 2 * fx),
    v = fy * fy * (3 - 2 * fy);
  const a = moewHash(i, j),
    b = moewHash(i + 1, j),
    c = moewHash(i, j + 1),
    d = moewHash(i + 1, j + 1);
  return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
}
function moewClamp(v) {
  return v < 0 ? 0 : v > 1 ? 1 : v;
}
function moewSmooth(e0, e1, v) {
  const t = moewClamp((v - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
}
/** Body regions from the head geometry: muzzle, ears, chest, paws and top of head (0…1). */
function moewRegions(g, x, y, h) {
  const r = g.r || 60,
    cx = g.cx,
    cy = g.cy;
  return {
    muzzle: moewSmooth(
      1,
      0.45,
      Math.hypot((x - cx) / (r * 0.62), (y - cy - r * 0.26) / (r * 0.42)),
    ),
    ears:
      moewSmooth(cy - r * 0.48, cy - r * 0.78, y) *
      moewSmooth(r * 0.08, r * 0.3, Math.abs(x - cx)),
    chest: moewSmooth(
      1,
      0.35,
      Math.hypot((x - cx) / (r * 0.55), (y - cy - r * 1.3) / (r * 0.65)),
    ),
    paws: moewSmooth(h * 0.86, h * 0.95, y),
    top: moewSmooth(cy - r * 0.1, cy - r * 0.8, y),
  };
}
/**
 * The pattern on this pixel: m is how much of colour c goes on, l how much it is
 * lightened toward cream (white chest, mitts, muzzle).
 */
function moewPattern(br, g, x, y, w, h) {
  const R = moewRegions(g, x, y, h);
  // Fine noise breaks pattern edges up so they look like fur, not paint.
  const fur = moewNoise(x / 2.2, y / 2.2) - 0.5;
  if (br.kind === 'patches') {
    const n =
      moewNoise(x / 40 + 3.1, y / 40) * 0.72 +
      moewNoise(x / 15, y / 15 + 7.7) * 0.28 +
      fur * 0.09 +
      R.top * 0.06;
    const white = Math.max(R.muzzle * 0.95, R.chest, R.paws);
    if (n > 0.52) {
      return {m: moewSmooth(0.52, 0.56, n) * (1 - white), c: br.a, l: 0};
    }
    return {m: moewSmooth(0.36, 0.32, n) * (1 - white), c: br.b, l: 0};
  }
  if (br.kind === 'points') {
    let m = Math.max(R.muzzle * 0.85, R.ears, R.paws * br.paws) * br.mask;
    m = moewClamp(m + fur * 0.5 * m);
    const l = br.mitts ? Math.max(R.chest * 0.8, R.paws) * br.mitts : 0;
    return {m: m * (1 - l), c: br.a, l: l};
  }
  if (br.kind === 'tabby' && br.classic) {
    // American Shorthair: a silver tabby with an M on the forehead, cheek lines,
    // stripes that wrap around the body, a soft dark patch on each side and banded legs.
    const r = g.r || 60,
      dx = Math.abs(x - g.cx);
    const j = fur * 0.3;
    const wob = moewNoise(x / 18, y / 18) * 1.4;
    const body = moewSmooth(g.cy + r * 0.6, g.cy + r * 0.95, y);
    const bands = moewSmooth(
      0.58 + j,
      0.86 + j,
      Math.sin(Math.hypot(dx * 0.7, y - g.cy) * 0.26 + wob),
    );
    const patch =
      moewSmooth(
        1,
        0.4,
        Math.hypot((dx - r * 0.7) / (r * 0.45), (y - h * 0.7) / (r * 0.4)),
      ) * moewSmooth(0.3, 0.6, moewNoise(x / 9, y / 9) + j);
    const swirl = Math.max(bands, patch * 0.7);
    const legs =
      moewSmooth(0.55 + j, 0.85 + j, Math.sin(y * 0.32 + wob)) *
      moewSmooth(h * 0.8, h * 0.88, y);
    const brow =
      moewSmooth(0.62 + j, 0.9 + j, Math.cos(dx * 0.42)) *
      moewSmooth(g.cy - r * 0.15, g.cy - r * 0.45, y) *
      moewSmooth(g.cy - r * 0.95, g.cy - r * 0.7, y) *
      moewSmooth(r * 0.5, r * 0.3, dx);
    const cheek =
      moewSmooth(0.6 + j, 0.9 + j, Math.sin((y - g.cy) * 0.55 - dx * 0.12)) *
      moewSmooth(r * 0.42, r * 0.6, dx) *
      moewSmooth(g.cy + r * 0.55, g.cy + r * 0.1, y) *
      moewSmooth(g.cy - r * 0.2, g.cy + r * 0.05, y);
    const pale = Math.max(R.muzzle, R.chest * 0.45);
    const m =
      Math.max(swirl * body * (1 - R.chest * 0.6), legs, brow, cheek) *
      0.9 *
      (1 - pale * 0.9);
    return {m: m, c: br.a, l: pale * br.light};
  }
  if (br.kind === 'tabby') {
    const j = fur * 0.35;
    const body = moewSmooth(
      0.5 + j,
      0.82 + j,
      Math.sin(
        y * 0.24 + Math.abs(x - g.cx) * 0.07 + moewNoise(x / 24, y / 24) * 3,
      ),
    );
    const brow =
      moewSmooth(0.55 + j, 0.85 + j, Math.sin((x - g.cx) * 0.34)) * R.top;
    const pale = Math.max(R.muzzle, R.chest);
    const m =
      Math.max(body * (1 - R.top), brow) *
      (br.soft || 0.85) *
      (1 - pale * 0.85);
    // Exotic: a plush coat, so the stripes blur into soft bands with cream tips.
    const plush = br.plush ? (moewNoise(x / 5, y / 5) - 0.5) * 0.25 : 0;
    return {
      m: moewClamp(m + plush * m),
      c: br.a,
      l: moewClamp(pale * (br.light || 0) + Math.max(0, plush)),
    };
  }
  if (br.kind === 'waves') {
    const s =
      Math.sin(x * 0.34 + Math.sin(y * 0.21) * 2.2) *
      Math.sin(y * 0.3 + Math.sin(x * 0.19) * 2);
    return {
      m: moewSmooth(0.35 + fur * 0.3, 0.8, s) * 0.42,
      c: br.a,
      l: R.muzzle * 0.3,
    };
  }
  if (br.kind === 'ticked') {
    const pale = R.muzzle * 0.7;
    const tick = moewHash(Math.floor(x), Math.floor(y)) > 0.66 ? 0.28 : 0;
    const back = moewSmooth(h * 0.75, h * 0.2, y) * 0.22;
    return {m: (tick + back) * (1 - pale), c: br.a, l: pale * br.light};
  }
  return {m: 0, c: 0, l: 0};
}
/** Recolours white fur in an image; ink lines and pink ears stay as they are. */
function moewRecolor(img, br, g) {
  const c = document.createElement('canvas');
  const w = (c.width = img.naturalWidth || img.width);
  const h = (c.height = img.naturalHeight || img.height);
  const x = c.getContext('2d');
  x.drawImage(img, 0, 0);
  if (!w || !h) {
    return c;
  }
  const data = x.getImageData(0, 0, w, h);
  const p = data.data;
  const rgb = n => [(n >> 16) & 255, (n >> 8) & 255, n & 255];
  const c0 = rgb(br.coat[0]),
    c1 = rgb(br.coat[1]),
    cream = rgb(0xfffaf2);
  for (let yy = 0; yy < h; yy++) {
    for (let xx = 0; xx < w; xx++) {
      const i = (yy * w + xx) * 4;
      if (p[i + 3] === 0) {
        continue;
      }
      const r = p[i],
        gg = p[i + 1],
        b = p[i + 2];
      const L = (0.299 * r + 0.587 * gg + 0.114 * b) / 255;
      const mx = Math.max(r, gg, b),
        mn = Math.min(r, gg, b);
      const sat = mx ? (mx - mn) / mx : 0;
      const fur = moewClamp((L - 0.42) / 0.3) * moewClamp(1 - (sat - 0.2) * 6);
      if (fur <= 0) {
        continue;
      }
      const t = moewClamp((L - 0.42) / 0.58);
      const pat = moewPattern(br, g, xx, yy, w, h);
      const pc = rgb(pat.c);
      const shade = 0.72 + 0.28 * t;
      for (let k = 0; k < 3; k++) {
        let base = c0[k] + (c1[k] - c0[k]) * t;
        base += (cream[k] * (0.8 + 0.2 * t) - base) * pat.l;
        const col = base + (pc[k] * shade - base) * pat.m;
        p[i + k] = Math.round(p[i + k] + (col - p[i + k]) * fur);
      }
    }
  }
  x.putImageData(data, 0, 0);
  return c;
}

const moewImages = {};
const moewRecolored = {};
/**
 * Builds sprites for the given skins (default: all) at this head and eye size and
 * calls done({skin: {pose: {src, w, h}}}).
 */
function moewBuildLook(parts, head, eyes, done, skins) {
  const want = (skins || MOEW_SKINS).filter(
    s => parts[s] || (MOEW_BREEDS[s] && parts.white),
  );
  const bases = {};
  want.forEach(s => {
    bases[MOEW_BREEDS[s] ? 'white' : s] = true;
  });
  let pending = 0;
  function settle() {
    if (--pending === 0) {
      safeFinish();
    }
  }
  function load(src) {
    let im = moewImages[src];
    if (!im) {
      im = new Image();
      im.src = src;
      moewImages[src] = im;
    }
    // complete is also true after an error, which would never fire again.
    if (!im.complete) {
      pending++;
      im.addEventListener('load', settle);
      im.addEventListener('error', settle);
    }
    return im;
  }
  const loaded = {};
  for (const skin in bases) {
    loaded[skin] = {};
    for (const pose in parts[skin]) {
      const p = parts[skin][pose];
      loaded[skin][pose] = {p: p, body: load(p.body), head: load(p.head)};
    }
  }
  function finish() {
    const out = {};
    for (const skin of want) {
      const br = MOEW_BREEDS[skin];
      const src = loaded[br ? 'white' : skin];
      out[skin] = {};
      for (const pose in src) {
        let j = src[pose];
        if (br) {
          const key = skin + '/' + pose;
          if (!moewRecolored[key]) {
            moewRecolored[key] = {
              p: j.p,
              body: moewRecolor(j.body, br, j.p.g),
              head: moewRecolor(j.head, br, j.p.g),
            };
          }
          j = moewRecolored[key];
        }
        out[skin][pose] = moewComposeCat(
          j,
          skin !== 'black',
          head,
          eyes,
          MOEW_BREEDS[skin],
        );
      }
    }
    done(out);
  }
  function safeFinish() {
    try {
      finish();
    } catch (e) {
      done({});
    }
  }
  if (pending === 0) {
    setTimeout(safeFinish, 0);
  }
}

function moewComposeCat(j, white, H, E) {
  const g = j.p.g,
    w = g.w,
    h = g.h;
  // Scaling the head about the neck pushes it up and out; grow the canvas so the
  // bottom middle (where the paws stand) stays put.
  const padTop = Math.ceil(Math.max(0, g.py * (H - 1)));
  const padX = Math.ceil(Math.max(0, g.px * (H - 1), (w - g.px) * (H - 1)));
  const c = document.createElement('canvas');
  c.width = w + padX * 2;
  c.height = h + padTop;
  const x = c.getContext('2d');
  x.drawImage(j.body, padX, padTop);
  x.save();
  x.translate(padX + g.px, padTop + g.py);
  x.scale(H, H);
  x.drawImage(j.head, -g.px, -g.py);
  x.restore();
  const ink = white ? '#151515' : '#ffffff';
  const fill = white ? '#ffffff' : '#0b0b0b';
  // Big eyes push apart instead of overlapping, and never outgrow the face.
  const e0 = g.eyes[0],
    e1 = g.eyes[g.eyes.length - 1];
  const mx = (e0[0] + e1[0]) / 2,
    my = (e0[1] + e1[1]) / 2;
  const d = Math.hypot(e1[0] - e0[0], e1[1] - e0[1]) || 1;
  const f = Math.min(E, (0.62 * d) / Math.max(e0[2], e1[2]));
  const spread = Math.max(1, (Math.max(e0[2], e1[2]) * f + 0.06 * d) / (d / 2));
  for (const e of g.eyes) {
    const cx = mx + (e[0] - mx) * spread,
      cy = my + (e[1] - my) * spread;
    const ex = padX + g.px + (cx - g.px) * H;
    const ey = padTop + g.py + (cy - g.py) * H;
    const s = H * f;
    const t = Math.max(1.5, g.t * s);
    x.lineWidth = t;
    x.strokeStyle = ink;
    x.lineCap = 'round';
    x.beginPath();
    if (g.closed) {
      const rx = e[2] * s,
        ry = Math.max(e[3], 6) * s;
      x.moveTo(ex - rx + t / 2, ey + ry * 0.45);
      x.quadraticCurveTo(ex, ey - ry * 1.25, ex + rx - t / 2, ey + ry * 0.45);
      x.stroke();
    } else {
      const rx = e[2] * s - t / 2,
        ry = e[3] * s - t / 2;
      x.ellipse(ex, ey, rx, ry, 0, 0, Math.PI * 2);
      x.fillStyle = fill;
      x.fill();
      x.stroke();
    }
  }
  return {src: c.toDataURL(), w: c.width, h: c.height};
}
