// Springs for the site's interactions, after Apple's Designing Fluid Interfaces: a spring is described by
// its damping ratio (1 = no overshoot) and its response (seconds to reach the target), starts from the
// value on screen and keeps its velocity when the target changes, so every motion can be interrupted.

export const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

type Params = { damping: number; response: number };
export const SNAPPY: Params = { damping: 1, response: 0.22 };
export const SMOOTH: Params = { damping: 1, response: 0.4 };
export const BOUNCY: Params = { damping: 0.72, response: 0.42 };

const active = new Set<Spring>();
let last = 0;
let frame = 0;

function loop(now: number) {
  const dt = Math.min(0.05, (now - last) / 1000 || 1 / 60);
  last = now;
  for (const spring of active) spring.step(dt);
  frame = active.size ? requestAnimationFrame(loop) : 0;
}

export class Spring {
  value: number;
  velocity = 0;
  target: number;
  private k = 0;
  private c = 0;

  constructor(value: number, private params: Params, private apply: (value: number) => void) {
    this.value = value;
    this.target = value;
    this.tune(params);
  }

  private tune({ damping, response }: Params) {
    this.k = (2 * Math.PI / response) ** 2;
    this.c = (4 * Math.PI * damping) / response;
  }

  /** Heads for a new target from wherever it is now, keeping its velocity. */
  to(target: number, params?: Params, velocity?: number) {
    if (params && params !== this.params) { this.params = params; this.tune(params); }
    if (velocity !== undefined) this.velocity = velocity;
    this.target = target;
    if (reduced) { this.value = target; this.velocity = 0; this.apply(target); return; }
    active.add(this);
    if (!frame) { last = performance.now(); frame = requestAnimationFrame(loop); }
  }

  /** Jumps straight to a value, for 1:1 tracking. */
  set(value: number) {
    this.value = this.target = value;
    this.velocity = 0;
    active.delete(this);
    this.apply(value);
  }

  step(dt: number) {
    // Small fixed substeps keep stiff springs stable whatever the frame rate.
    const steps = Math.ceil(dt / (1 / 240));
    const h = dt / steps;
    for (let i = 0; i < steps; i++) {
      const force = -this.k * (this.value - this.target) - this.c * this.velocity;
      this.velocity += force * h;
      this.value += this.velocity * h;
    }
    if (Math.abs(this.value - this.target) < 0.0005 && Math.abs(this.velocity) < 0.005) {
      this.value = this.target;
      this.velocity = 0;
      active.delete(this);
    }
    this.apply(this.value);
  }
}

/** A spring's step response as a CSS linear() easing and its settle time, for state changes CSS animates. */
export function springEasing({ damping, response }: Params) {
  const k = (2 * Math.PI / response) ** 2;
  const c = (4 * Math.PI * damping) / response;
  let x = 0;
  let v = 0;
  const h = 1 / 600;
  const samples: number[] = [];
  let t = 0;
  let settled = 0;
  while (t < 3) {
    for (let i = 0; i < 10; i++) { v += (-k * (x - 1) - c * v) * h; x += v * h; t += h; }
    samples.push(x);
    if (Math.abs(x - 1) < 0.001 && Math.abs(v) < 0.01) { if (++settled > 6) break; } else settled = 0;
  }
  const points = samples.map((s) => +s.toFixed(4));
  points[points.length - 1] = 1;
  return { easing: `linear(0, ${points.join(', ')})`, duration: Math.round(t * 1000) };
}
