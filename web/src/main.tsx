import './styles.css';
import { createRoot } from 'react-dom/client';
import { flushSync } from 'react-dom';
import { interactions } from './interactions';

type Theme = 'light' | 'dark';
const theme = (): Theme => (document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light');
const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

// Each island loads its Libraries.dev component on demand, so the page paints from the server's HTML first.
const loaders: Record<string, () => Promise<(el: HTMLElement, props: any) => JSX.Element>> = {
  orb: () => import('./islands/orb').then((m) => m.default),
  beam: () => import('./islands/beam').then((m) => m.default),
  voice: () => import('./islands/voice').then((m) => m.default),
  fix: () => import('./islands/fix').then((m) => m.default),
  goo: () => import('./islands/goo').then((m) => m.default),
  ring: () => import('./islands/ring').then((m) => m.default),
  metal: () => import('./islands/metal').then((m) => m.default),
  hero: () => import('./islands/hero').then((m) => m.default),
};

async function mountIslands() {
  // Outer islands first: a beam re-renders its contents, and the islands inside mount after it.
  for (;;) {
    const el = document.querySelector<HTMLElement>('[data-island]:not([data-mounted])');
    if (!el) break;
    el.dataset.mounted = '';
    const load = loaders[el.dataset.island!];
    if (!load) continue;
    try {
      const make = await load();
      const props = el.dataset.props ? JSON.parse(el.dataset.props) : {};
      const node = make(el, props);
      const root = createRoot(el);
      flushSync(() => root.render(node));
    } catch (error) {
      console.error('island', el.dataset.island, error);
    }
  }
}

function copy() {
  document.addEventListener('click', async (event) => {
    const button = (event.target as Element).closest<HTMLButtonElement>('[data-copy]');
    if (!button) return;
    try { await navigator.clipboard.writeText(button.dataset.copy!); } catch { return; }
    button.setAttribute('data-copied', '');
    const tip = button.querySelector('.tip');
    if (tip) tip.textContent = button.dataset.done!;
    setTimeout(() => {
      button.removeAttribute('data-copied');
      if (tip) tip.textContent = button.dataset.label!;
    }, 1600);
  });
}

function codeCopy() {
  const prose = document.querySelector<HTMLElement>('.prose');
  if (!prose) return;
  for (const pre of prose.querySelectorAll('pre')) {
    const button = document.createElement('button');
    button.type = 'button';
    button.className = 'copy';
    button.dataset.copy = pre.textContent ?? '';
    button.dataset.label = prose.dataset.copyLabel!;
    button.dataset.done = prose.dataset.copiedLabel!;
    button.ariaLabel = prose.dataset.copyLabel!;
    button.innerHTML = '<svg class="i-copy" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.6"><rect x="5" y="5" width="9" height="9" rx="2"/><path d="M11 5V3.5A1.5 1.5 0 0 0 9.5 2h-6A1.5 1.5 0 0 0 2 3.5v6A1.5 1.5 0 0 0 3.5 11H5"/></svg><svg class="i-check" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="2"><path d="m3 8.5 3.2 3L13 4.5"/></svg>';
    pre.append(button);
  }
}

function menus() {
  const lang = document.querySelector<HTMLElement>('[data-lang-menu]');
  const button = lang?.querySelector('button');
  const close = () => { lang?.removeAttribute('data-open'); button?.setAttribute('aria-expanded', 'false'); };
  button?.addEventListener('click', (e) => {
    e.stopPropagation();
    const open = !lang!.hasAttribute('data-open');
    lang!.toggleAttribute('data-open', open);
    button.setAttribute('aria-expanded', String(open));
  });
  document.addEventListener('click', (e) => { if (!lang?.contains(e.target as Node)) close(); });
  document.addEventListener('keydown', (e) => { if (e.key === 'Escape') close(); });
  for (const a of document.querySelectorAll<HTMLAnchorElement>('[data-lang]')) {
    a.addEventListener('click', () => { try { localStorage.setItem('vibex-lang', a.dataset.lang!); } catch {} });
  }
  document.querySelector('[data-theme-toggle]')?.addEventListener('click', () => {
    const next = theme() === 'dark' ? 'light' : 'dark';
    document.documentElement.dataset.theme = next;
    try { localStorage.setItem('vibex-theme', next); } catch {}
  });
  const side = document.querySelector<HTMLElement>('.docs-side');
  document.querySelector('[data-docs-toggle]')?.addEventListener('click', () => side?.toggleAttribute('data-open'));
}

function reveal() {
  const items = document.querySelectorAll<HTMLElement>('.reveal');
  if (reduced || !('IntersectionObserver' in window)) { items.forEach((el) => el.setAttribute('data-in', '')); return; }
  const io = new IntersectionObserver((entries) => {
    for (const entry of entries) if (entry.isIntersecting) { entry.target.setAttribute('data-in', ''); io.unobserve(entry.target); }
  }, { rootMargin: '0px 0px -8% 0px' });
  items.forEach((el) => io.observe(el));
}

interactions();
copy();
codeCopy();
menus();
reveal();
mountIslands();
