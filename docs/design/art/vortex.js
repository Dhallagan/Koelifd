// Original engraved vortex, drawn line by line like a burin cut.
// draw(ctx, W, H, opts): opts { cx, cy, squash, lines, bead, figure, invert }
// figure: [x, y, length, angle] (fractions of W; angle in radians, the way the head points): you, diving in
function engraveVortex(ctx, W, H, o) {
  const cx = o.cx * W, cy = o.cy * H, R = Math.hypot(W, H) * 0.75;
  const ink = o.invert ? '#F2F0EC' : '#141414', paper = o.invert ? '#141414' : '#F2F0EC';
  ctx.fillStyle = paper; ctx.fillRect(0, 0, W, H);
  // deterministic noise
  let seed = 7; const rnd = () => (seed = (seed * 16807) % 2147483647) / 2147483647;
  const core = o.core * Math.min(W, H);
  ctx.lineCap = 'round';
  const N = o.lines;
  for (let i = 0; i < N; i++) {
    const a0 = (i / N) * Math.PI * 2 + rnd() * 0.02;
    const wob = rnd() * 0.6;
    let prev = null;
    for (let s = 0; s <= 900; s++) {
      const t = s / 900;
      const r = core * 0.9 + (R - core) * Math.pow(1 - t, 2.2);
      const th = a0 + t * o.turns * Math.PI * 2 + Math.sin(t * 9 + wob * 6) * 0.03;
      const x = cx + Math.cos(th) * r, y = cy + Math.sin(th) * r * o.squash;
      if (prev) {
        // tone: dark near the core, and darker on the far wall (away from the light at upper left)
        const d = r / core;
        const lit = 0.5 + 0.5 * Math.cos(th - o.light);
        let tone = 0.02 + 0.95 * Math.exp(-(d - 1) * 1.5);
        tone *= 0.25 + 1.5 * Math.pow(1 - lit, 1.3);
        tone += 0.06 * Math.sin(th * 3 + d * 2.5 + wob * 9);
        if (d < 1.05) tone = 1;
        tone = Math.min(Math.max(tone, 0.02), 1);
        const gap = (2 * Math.PI * r) / N; // spacing between neighbouring lines
        const w = Math.max(0.22, Math.min(gap * tone, gap * 0.98));
        ctx.strokeStyle = ink; ctx.lineWidth = w;
        ctx.beginPath(); ctx.moveTo(prev[0], prev[1]); ctx.lineTo(x, y); ctx.stroke();
      }
      prev = [x, y];
    }
  }
  // the core
  ctx.fillStyle = ink; ctx.beginPath(); ctx.ellipse(cx, cy, core, core * o.squash, 0, 0, 7); ctx.fill();
  // stippled stars in the core
  ctx.fillStyle = paper;
  for (let i = 0; i < o.stars; i++) { const a = rnd() * 7, d = Math.sqrt(rnd()) * core * 0.85;
    ctx.globalAlpha = 0.3 + rnd() * 0.7; ctx.beginPath(); ctx.arc(cx + Math.cos(a) * d, cy + Math.sin(a) * d * o.squash, rnd() * core * 0.018 + 0.3, 0, 7); ctx.fill(); }
  ctx.globalAlpha = 1;
  // the bead: you, on the way in (same bead as Koe's Waiting tile)
  if (o.bead) { const [bx, by, br] = o.bead;
    ctx.fillStyle = paper; ctx.beginPath(); ctx.arc(bx * W, by * H, br * W + W * 0.012, 0, 7); ctx.fill();
    ctx.fillStyle = ink; ctx.beginPath(); ctx.arc(bx * W, by * H, br * W, 0, 7); ctx.fill();
    // engraved shading on the bead: horizontal cuts
    ctx.strokeStyle = paper; ctx.lineWidth = W * 0.0035;
    for (let k = -4; k <= 4; k++) { const yy = by * H + k * br * W * 0.2, half = Math.sqrt(Math.max(0, (br * W) ** 2 - (k * br * W * 0.2) ** 2));
      if (k < -1) { ctx.beginPath(); ctx.moveTo(bx * W - half * 0.7, yy); ctx.lineTo(bx * W + half * 0.2 * (k + 2), yy); ctx.stroke(); } }
  }
  // the jumper: an original engraved figure in free fall, head first toward the core,
  // cut like the rest (inspired by, not traced from, the engraved diver in the reference)
  if (o.figure) { const [fx, fy, fl, fa] = o.figure; const L = fl * W;
    ctx.save(); ctx.translate(fx * W, fy * H); ctx.rotate(fa); ctx.translate(-0.5 * L, 0);
    // limbs as tapered strokes: [[x, y, halfWidth], ...] in body lengths, +x toward the head, -y is the back
    // side view of a dive: arms together past the head, body long, legs together with a soft knee
    const parts = [
      [[0.4, 0.0, 0.07], [0.5, 0.02, 0.065], [0.63, 0.0, 0.095]],                       // torso: hips, waist, chest
      [[0.66, 0.03, 0.04], [0.71, 0.045, 0.036]],                                     // neck
      [[0.63, -0.06, 0.042], [0.8, -0.1, 0.032], [0.97, -0.09, 0.024]],                // arms, over and past the head
      [[0.64, -0.03, 0.038], [0.8, -0.065, 0.03], [0.96, -0.06, 0.022]],
      [[0.42, -0.02, 0.065], [0.22, -0.05, 0.046], [0.05, -0.02, 0.03]],               // legs, a soft knee
      [[0.41, 0.03, 0.062], [0.23, 0.02, 0.044], [0.07, 0.045, 0.029]],
    ];
    const pt = (x, y) => [x * L, y * L];
    // each piece is its own closed shape, so overlaps never cancel out
    const shapes = [];
    for (const part of parts) {
      const left = [], right = [];
      for (let i = 0; i < part.length; i++) {
        const [x, y, w] = part[i]; const [nx, ny] = part[Math.min(i + 1, part.length - 1)], [px, py] = part[Math.max(i - 1, 0)];
        const dx = nx - px, dy = ny - py, n = Math.hypot(dx, dy) || 1;
        left.push(pt(x - (dy / n) * w, y + (dx / n) * w)); right.push(pt(x + (dy / n) * w, y - (dx / n) * w));
      }
      const limb = new Path2D(); limb.moveTo(...left[0]); for (const q of left.slice(1)) limb.lineTo(...q);
      for (const q of right.reverse()) limb.lineTo(...q); limb.closePath(); shapes.push(limb);
      for (const [x, y, w] of part) { const joint = new Path2D(); joint.arc(...pt(x, y), w * L, 0, 7); shapes.push(joint); }
    }
    const oval = (x, y, rx, ry, rot) => { const e = new Path2D(); e.ellipse(...pt(x, y), rx * L, ry * L, rot, 0, 7); shapes.push(e); };
    oval(0.775, 0.05, 0.075, 0.066, 0.2);    // head, tucked under the arms
    oval(0.99, -0.08, 0.04, 0.024, 0);        // hands together
    oval(0.02, -0.005, 0.05, 0.022, 0.1);     // pointed feet
    // a paper halo cuts the figure out of the lines
    ctx.strokeStyle = paper; ctx.fillStyle = paper; ctx.lineWidth = W * 0.03; ctx.lineJoin = 'round';
    for (const sh of shapes) { ctx.stroke(sh); ctx.fill(sh); }
    // the figure, engraved on its own layer: ink, then fine paper cuts along the body on the lit back
    const layer = document.createElement('canvas'); layer.width = W; layer.height = H;
    const g = layer.getContext('2d'); g.setTransform(ctx.getTransform());
    g.fillStyle = ink; for (const sh of shapes) g.fill(sh);
    g.globalCompositeOperation = 'source-atop'; g.strokeStyle = paper; g.lineCap = 'round';
    for (let y = -0.32; y < 0.32; y += 0.016) {
      const lit = Math.max(0, Math.min(1, (0.03 - y) / 0.22));
      if (lit <= 0) continue;
      g.lineWidth = L * 0.008 * lit;
      g.beginPath(); g.moveTo(...pt(-0.1, y + 0.03)); g.bezierCurveTo(...pt(0.3, y - 0.02), ...pt(0.7, y - 0.03), ...pt(1.1, y + 0.01)); g.stroke();
    }
    ctx.save(); ctx.setTransform(1, 0, 0, 1, 0, 0); ctx.drawImage(layer, 0, 0); ctx.restore();
    ctx.restore();
    ctx.restore();
  }
}
