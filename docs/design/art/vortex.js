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
  // the jumper: an original diving figure, head first toward the core, cut like the rest
  if (o.figure) { const [fx, fy, fl, fa] = o.figure; const L = fl * W;
    ctx.save(); ctx.translate(fx * W, fy * H); ctx.rotate(fa); ctx.translate(-0.5 * L, 0);
    const P = (x, y) => [x * L, y * L];
    // spread out in free fall, seen from above: arms bent forward, legs bent back
    const limbs = [
      [[0.68, -0.08], [0.69, -0.25], [0.87, -0.32]],
      [[0.68, 0.08], [0.69, 0.25], [0.87, 0.32]],
      [[0.40, -0.05], [0.21, -0.17], [0.03, -0.12]],
      [[0.40, 0.05], [0.21, 0.17], [0.03, 0.12]],
    ];
    const torso = [P(0.71, -0.095), P(0.71, 0.095), P(0.39, 0.065), P(0.39, -0.065)];
    const shape = (extra) => {
      ctx.lineJoin = 'round'; ctx.lineCap = 'round';
      for (const l of limbs) { ctx.lineWidth = L * 0.075 + extra; ctx.beginPath();
        ctx.moveTo(...P(...l[0])); ctx.lineTo(...P(...l[1])); ctx.lineTo(...P(...l[2])); ctx.stroke(); }
      ctx.lineWidth = extra + L * 0.03; ctx.beginPath(); ctx.moveTo(...torso[0]);
      for (const q of torso.slice(1)) ctx.lineTo(...q); ctx.closePath(); ctx.fill(); ctx.stroke();
      ctx.beginPath(); ctx.arc(...P(0.83, 0), L * 0.075 + extra / 2, 0, 7); ctx.fill();
    };
    ctx.fillStyle = paper; ctx.strokeStyle = paper; shape(W * 0.024);   // a paper halo cuts it out of the lines
    ctx.fillStyle = ink; ctx.strokeStyle = ink; shape(0);
    // engraved light along the lit edge: short paper cuts parallel to the body
    ctx.strokeStyle = paper; ctx.lineWidth = L * 0.009; ctx.lineCap = 'round';
    for (let k = 0; k < 2; k++) { const y = -0.05 + k * 0.025;
      ctx.beginPath(); ctx.moveTo(...P(0.42, y + 0.01)); ctx.lineTo(...P(0.6 - k * 0.05, y)); ctx.stroke(); }
    ctx.beginPath(); ctx.arc(...P(0.83, 0), L * 0.048, Math.PI * 1.05, Math.PI * 1.55); ctx.stroke();
    ctx.restore();
  }
}
