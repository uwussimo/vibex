import { Spring, SNAPPY, SMOOTH, BOUNCY, reduced, springEasing } from './motion';

// Everything listens on the document, so elements the islands re-render keep working.

const PRESS = '.btn, .icon-btn-pill, .nav-pill, .copy, .goo-toggle button, .lang-menu a, .docs-side a, .pager a, .faq summary, .log-tag, .docs-hero-cards a, .footer-col a, .brand';

/** Pressed things shrink the moment the pointer goes down and spring back, a little bouncy, on release. */
function press() {
  const springs = new WeakMap<HTMLElement, Spring>();
  const held = new Set<HTMLElement>();
  const spring = (el: HTMLElement) => {
    let s = springs.get(el);
    if (!s) { s = new Spring(1, SNAPPY, (v) => { el.style.scale = v === 1 ? '' : String(v); }); springs.set(el, s); }
    return s;
  };
  const depth = (el: HTMLElement) => (el.matches('.copy, .icon-btn-pill') ? 0.88 : el.matches('.docs-side a, .lang-menu a, .footer-col a, .faq summary') ? 0.98 : 0.96);
  document.addEventListener('pointerdown', (e) => {
    const el = (e.target as Element).closest<HTMLElement>(PRESS);
    if (!el || e.button !== 0) return;
    held.add(el);
    spring(el).to(depth(el), SNAPPY);
  });
  const release = () => { for (const el of held) spring(el).to(1, BOUNCY); held.clear(); };
  document.addEventListener('pointerup', release);
  document.addEventListener('pointercancel', release);
  document.addEventListener('pointerleave', release);
  // Dragging off a pressed button lets it go, like a cancelled tap.
  document.addEventListener('pointermove', (e) => {
    for (const el of held) {
      const r = el.getBoundingClientRect();
      const pad = 12;
      const inside = e.clientX > r.left - pad && e.clientX < r.right + pad && e.clientY > r.top - pad && e.clientY < r.bottom + pad;
      spring(el).to(inside ? depth(el) : 1, inside ? SNAPPY : BOUNCY);
    }
  });
}

type Tilt = { rx: Spring; ry: Spring; lift: Spring; el: HTMLElement; max: number };

/** Cards, phones and the hero window lean toward the pointer and catch a soft light where it is. */
function tilt() {
  const tilts = new WeakMap<HTMLElement, Tilt>();
  let current: Tilt | null = null;
  const render = (t: Tilt) => {
    const { rx, ry, lift, el } = t;
    const still = rx.value === 0 && ry.value === 0 && lift.value === 0;
    el.style.transform = still ? '' : `perspective(1000px) rotateX(${rx.value.toFixed(3)}deg) rotateY(${ry.value.toFixed(3)}deg) translateY(${lift.value.toFixed(2)}px)`;
  };
  const get = (el: HTMLElement): Tilt => {
    let t = tilts.get(el);
    if (!t) {
      const max = Number(el.dataset.tilt || 3);
      const self = {} as Tilt;
      Object.assign(self, {
        el, max,
        rx: new Spring(0, SMOOTH, () => render(self)),
        ry: new Spring(0, SMOOTH, () => render(self)),
        lift: new Spring(0, SMOOTH, () => render(self)),
      });
      t = self;
      tilts.set(el, t);
    }
    return t;
  };
  const leave = (t: Tilt) => {
    t.rx.to(0, BOUNCY);
    t.ry.to(0, BOUNCY);
    t.lift.to(0, BOUNCY);
    t.el.removeAttribute('data-lit');
  };
  document.addEventListener('pointermove', (e) => {
    if (e.pointerType === 'touch') return;
    const el = (e.target as Element).closest<HTMLElement>('[data-tilt]');
    if (current && current.el !== el) { leave(current); current = null; }
    if (!el) return;
    // A revealed element's own transition would smooth every frame into a lag; the springs own it now.
    if (el.style.transition !== 'none') el.style.transition = 'none';
    const t = (current = get(el));
    const r = el.getBoundingClientRect();
    const px = (e.clientX - r.left) / r.width - 0.5;
    const py = (e.clientY - r.top) / r.height - 0.5;
    t.ry.to(px * t.max * 2, SMOOTH);
    t.rx.to(-py * t.max * 2, SMOOTH);
    t.lift.to(el.dataset.lift === '0' ? 0 : -3, SMOOTH);
    el.style.setProperty('--mx', `${(px + 0.5) * 100}%`);
    el.style.setProperty('--my', `${(py + 0.5) * 100}%`);
    el.setAttribute('data-lit', '');
  });
  document.addEventListener('pointerleave', () => { if (current) { leave(current); current = null; } });
}

/** The main buttons lean toward the pointer a few pixels, and settle back with a little bounce. */
function magnetic() {
  const springs = new WeakMap<HTMLElement, [Spring, Spring]>();
  let current: HTMLElement | null = null;
  const pair = (el: HTMLElement) => {
    let p = springs.get(el);
    if (!p) {
      const render = () => { const [x, y] = p!; el.style.translate = x.value === 0 && y.value === 0 ? '' : `${x.value.toFixed(2)}px ${y.value.toFixed(2)}px`; };
      p = [new Spring(0, SMOOTH, render), new Spring(0, SMOOTH, render)];
      springs.set(el, p);
    }
    return p;
  };
  document.addEventListener('pointermove', (e) => {
    if (e.pointerType === 'touch') return;
    const el = (e.target as Element).closest<HTMLElement>('[data-magnetic]');
    if (current && current !== el) { const [x, y] = pair(current); x.to(0, BOUNCY); y.to(0, BOUNCY); }
    current = el;
    if (!el) return;
    const r = el.getBoundingClientRect();
    const [x, y] = pair(el);
    x.to(((e.clientX - r.left) / r.width - 0.5) * 8, SMOOTH);
    y.to(((e.clientY - r.top) / r.height - 0.5) * 6, SMOOTH);
  });
}

/** One highlight that glides between the items of a list, instead of each item lighting up on its own. */
function glide(container: HTMLElement, items: string, axis: 'x' | 'y', className: string) {
  const spot = document.createElement('span');
  spot.className = `glide ${className}`;
  spot.setAttribute('aria-hidden', 'true');
  container.prepend(spot);
  container.classList.add('has-glide');
  let shown = false;
  const pos = new Spring(0, SMOOTH, (v) => { spot.style.translate = axis === 'x' ? `${v}px 0` : `0 ${v}px`; });
  const size = new Spring(0, SMOOTH, (v) => { spot.style[axis === 'x' ? 'width' : 'height'] = `${v}px`; });
  const cross = new Spring(0, SMOOTH, (v) => { spot.style[axis === 'x' ? 'height' : 'width'] = `${v}px`; });
  const other = new Spring(0, SMOOTH, (v) => { spot.style[axis === 'x' ? 'top' : 'left'] = `${v}px`; });
  const fade = new Spring(0, SNAPPY, (v) => { spot.style.opacity = String(v); });
  container.addEventListener('pointerover', (e) => {
    const item = (e.target as Element).closest<HTMLElement>(items);
    if (!item || !container.contains(item)) return;
    const c = container.getBoundingClientRect();
    const r = item.getBoundingClientRect();
    const at = axis === 'x' ? r.left - c.left : r.top - c.top + container.scrollTop;
    const length = axis === 'x' ? r.width : r.height;
    const across = axis === 'x' ? r.height : r.width;
    const offset = axis === 'x' ? r.top - c.top : r.left - c.left;
    // The first time in, it appears where the pointer is rather than flying in from the corner.
    if (!shown || size.value === 0) { pos.set(at); size.set(length); cross.set(across); other.set(offset); }
    else { pos.to(at); size.to(length); cross.to(across); other.to(offset); }
    shown = true;
    fade.to(1);
  });
  container.addEventListener('pointerleave', () => { fade.to(0); shown = false; });
}

/** FAQ answers open and close on a spring; clicking again mid-way reverses from where it is. */
function accordions() {
  for (const details of document.querySelectorAll<HTMLDetailsElement>('.faq details')) {
    const summary = details.querySelector('summary')!;
    let opening = details.open;
    const height = new Spring(0, SMOOTH, (v) => {
      details.style.height = `${v}px`;
      if (v === height.target) {
        if (!opening) details.open = false;
        details.removeAttribute('data-closing');
        details.style.height = '';
        details.style.overflow = '';
      }
    });
    summary.addEventListener('click', (e) => {
      if (reduced) return;
      e.preventDefault();
      const from = details.getBoundingClientRect().height;
      details.style.overflow = 'hidden';
      opening = !opening;
      details.toggleAttribute('data-closing', !opening);
      if (opening) details.open = true;
      details.style.height = 'auto';
      const to = opening ? details.scrollHeight : summary.getBoundingClientRect().height;
      details.style.height = `${from}px`;
      if (height.velocity === 0) height.value = from;
      height.to(to, opening ? SMOOTH : SNAPPY);
    });
  }
}

/** Springs for what CSS animates (menus, toggles, icon swaps), as linear() easings on :root. */
function cssSprings() {
  const root = document.documentElement.style;
  for (const [name, params] of Object.entries({ snappy: SNAPPY, smooth: SMOOTH, bouncy: BOUNCY })) {
    const { easing, duration } = springEasing(params);
    root.setProperty(`--spring-${name}`, easing);
    root.setProperty(`--spring-${name}-d`, `${duration}ms`);
  }
}

export function interactions() {
  cssSprings();
  if (reduced) return;
  press();
  tilt();
  magnetic();
  const menu = document.querySelector<HTMLElement>('.site-nav-menu');
  if (menu) glide(menu, '.nav-pill', 'x', 'glide-pill');
  const side = document.querySelector<HTMLElement>('.docs-side');
  if (side) glide(side, 'a', 'y', 'glide-side');
  const versus = document.querySelector<HTMLElement>('.versus');
  if (versus) glide(versus, '.vs-row:not(.vs-head)', 'y', 'glide-row');
  accordions();
}
