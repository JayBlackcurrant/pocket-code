// 20 s, 120 BPM, A minor. Everything sits on one grid counted from frame 0.
import { writeFileSync } from 'node:fs';
const sr = 48000, N = sr * 20, L = new Float32Array(N), R = new Float32Array(N), sL = new Float32Array(N), sR = new Float32Array(N);
let seed = 5; const rnd = () => ((seed = (seed * 16807) % 2147483647) / 2147483647) * 2 - 1;
const hz = m => 440 * 2 ** ((m - 69) / 12), T = 2 * Math.PI;
function add(at, len, fn, g = 1, pan = 0, send = 0) {
  const s = Math.round(at * sr), l = Math.cos((pan + 1) * Math.PI / 4), r = Math.sin((pan + 1) * Math.PI / 4);
  for (let i = 0; i < len * sr && s + i < N; i++) { if (s + i < 0) continue; const v = fn(i / sr) * g; L[s + i] += v * l; R[s + i] += v * r; sL[s + i] += v * l * send; sR[s + i] += v * r * send; }
}
const fadeEnd = (t, len, f = .01) => Math.min(1, (len - t) / f);
const kick = (at, g = .62) => add(at, .32, t => Math.sin(T * (47 * t + 95 * (1 - Math.exp(-t * 32)) / 32)) * Math.exp(-t * 11) * Math.min(1, t * 900) * fadeEnd(t, .32), g);
const hat = (at, g, p) => { let a = 0; add(at, .06, t => { const n = rnd(); a += (n - a) * .45; return (n - a) * Math.exp(-t * 75); }, g, p, .1); };
const clap = (at, g = .16) => { let a = 0, b = 0; add(at, .2, t => { const n = rnd(); a += (n - a) * .3; b += (a - b) * .08; return (a - b) * Math.exp(-t * 22) * Math.min(1, t * 400); }, g * 2.2, 0, .35); };
const bass = (at, m, len, g = .3) => add(at, len, t => { const p = T * hz(m) * t; return (Math.sin(p) + .32 * Math.sin(2 * p) + .12 * Math.sin(3 * p)) * Math.min(1, t * 120) * Math.exp(-t * 2.2) * fadeEnd(t, len, .03); }, g);
const pluck = (at, m, g = .12, p = 0, d = 5) => add(at, 1.4, t => { const w = T * hz(m) * t; return (Math.sin(w) + .4 * Math.sin(2 * w) * Math.exp(-t * 7) + .18 * Math.sin(3 * w) * Math.exp(-t * 14)) * Math.exp(-t * d) * Math.min(1, t * 350) * fadeEnd(t, 1.4); }, g, p, .5);
const pad = (at, ms, len, g = .035) => ms.forEach((m, k) => [-.06, .06].forEach((dt, j) => add(at, len, t => { const w = T * hz(m + dt) * t; return (Math.sin(w) + .25 * Math.sin(2 * w)) * Math.min(1, t / .25) * fadeEnd(t, len, .3); }, g, (j ? 1 : -1) * (.3 + k * .15), .4)));
// Am F C G, one bar (2 s) each; bar 10 lands home on Am.
const ch = [[57, 60, 64], [53, 57, 60], [48, 55, 64], [55, 59, 62]], root = [33, 29, 36, 31];
const bars = [0, 1, 2, 3, 0, 1, 2, 3, 0, 0];
bars.forEach((c, b) => {
  const at = b * 2, full = at >= 3.5, last = b === 9, [x, y, z] = ch[c];
  pad(at, ch[c].map(m => m + 0), last ? 2 : 2.15, b < 2 ? .022 : .032);
  for (let q = 0; q < 4; q++) {
    const tt = at + q * .5;
    if (tt >= 3.5 && tt < 19) { kick(tt); if (q % 2) clap(tt); }
    if (tt < 3.5 && q % 2 === 0) kick(tt, .4);
    if (tt >= 3.5 && tt < 19) { hat(tt + .25, .1, .2); hat(tt + .125, .035, -.3); hat(tt + .375, .04, .35); }
  }
  if (full || at + 1.5 >= 3.5 || last) for (const [o, l, up] of last ? [[0, 1.6, 0]] : [[0, .45, 0], [.75, .22, 0], [1, .4, 0], [1.75, .22, 12]]) if (at + o >= 3.5) bass(at + o, root[c] + up, l);
  const arp = [x, z, y + 12, z, x + 12, z, y + 12, z + 12];
  if (at >= 3 && !last) arp.forEach((m, i) => pluck(at + i * .25, m + 12, .075, i % 2 ? .35 : -.35));
  else if (!last) [0, .5, 1, 1.5].forEach((o, i) => pluck(at + o, [x, y, z, y][i] + 12, .06, i % 2 ? .3 : -.3));
});
// Effects: same key, same reverb, tucked under the music.
const whoosh = (hit, g = .05) => { let a = 0; add(hit - .3, .55, t => { const e = Math.sin(Math.PI * Math.min(1, t / .55)) ** 2, k = .03 + .18 * e; a += (rnd() - a) * k; return a * e; }, g * 4, 0, .4); };
const tap = (at, m) => { pluck(at, m, .1, 0, 16); add(at, .03, t => rnd() * Math.exp(-t * 220), .05); };
[3.5, 7, 10, 13, 15, 17].forEach(h => whoosh(h));
pluck(0, 76, .13, 0, 3); pluck(.25, 81, .12, .1, 3);                 // "Claude needs a yes"
tap(2.75, 76); tap(9.25, 72); tap(14.75, 74);
for (let i = 0; i < 12; i++) hat(7.5 + i * .125, .03, (i % 3 - 1) * .25); // typing, on 16ths
[14, 14.125].forEach((s, i) => pluck(s, [79, 83][i], .07, .2, 6));       // reloaded
[[15.5, .05], [17, .035], [18.5, .03]].forEach(([at, g]) => [69, 72, 76, 81, 84, 88].forEach((m, i) => pluck(at + i * .0625, m + 12, g, (i % 2 ? .5 : -.5), 4))); // confetti
[57, 64, 69, 72, 76].forEach((m, i) => pluck(19, m + 12, .07, (i - 2) * .2, 2.2)); kick(19, .5);
// Small stereo room.
for (const [src, out, ds] of [[sL, L, [1557, 1617, 1491, 1422]], [sR, R, [1580, 1640, 1514, 1445]]]) {
  const w = new Float32Array(N);
  for (const d0 of ds) { const d = d0 * 2, buf = new Float32Array(d); let lp = 0; for (let i = 0; i < N; i++) { const y = buf[i % d]; lp += (y - lp) * .35; buf[i % d] = src[i] + lp * .74; w[i] += y * .16; } }
  for (let i = 0; i < N; i++) out[i] += w[i];
}
let pk = 0; for (let i = 0; i < N; i++) { const f = Math.min(1, i / 200) * Math.min(1, (N - i) / (sr * .5)); L[i] = Math.tanh(L[i] * 1.15) * f; R[i] = Math.tanh(R[i] * 1.15) * f; pk = Math.max(pk, Math.abs(L[i]), Math.abs(R[i])); }
const b = Buffer.alloc(44 + N * 4), g = .84 / pk; b.write('RIFF', 0); b.writeUInt32LE(36 + N * 4, 4); b.write('WAVEfmt ', 8); b.writeUInt32LE(16, 16); b.writeUInt16LE(1, 20); b.writeUInt16LE(2, 22); b.writeUInt32LE(sr, 24); b.writeUInt32LE(sr * 4, 28); b.writeUInt16LE(4, 32); b.writeUInt16LE(16, 34); b.write('data', 36); b.writeUInt32LE(N * 4, 40);
let rms = 0; const per = Array(20).fill(0); for (let i = 0; i < N; i++) { b.writeInt16LE(Math.round(L[i] * g * 32767), 44 + i * 4); b.writeInt16LE(Math.round(R[i] * g * 32767), 46 + i * 4); rms += (L[i] * g) ** 2; per[Math.floor(i / sr)] += (L[i] * g) ** 2; }
writeFileSync('music.wav', b); console.log('peak before gain', pk.toFixed(2), 'rms dB', (10 * Math.log10(rms / N)).toFixed(1), per.map(v => (10 * Math.log10(v / sr + 1e-9)).toFixed(0)).join(' '));
