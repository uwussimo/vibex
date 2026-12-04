import { useEffect, useRef, useState } from 'react';
import { Liquid } from 'liquid-gooey';

type Props = { apps: string[]; before: string; after: string };

// Five app icons float apart. "With Vibex" snaps them edge to edge under a title bar, and the goo
// bridges the seams, so they become one window.
function Goo({ apps, before, after }: Props) {
  const [merged, setMerged] = useState(false);
  const [dark, setDark] = useState(document.documentElement.dataset.theme === 'dark');
  const [width, setWidth] = useState(800);
  const field = useRef<HTMLDivElement>(null);
  const buttons = useRef<(HTMLButtonElement | null)[]>([]);
  const [thumb, setThumb] = useState({ x: 0, w: 0 });
  const touched = useRef(false);

  useEffect(() => {
    const mo = new MutationObserver(() => setDark(document.documentElement.dataset.theme === 'dark'));
    mo.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
    const ro = new ResizeObserver(([e]) => setWidth(e.contentRect.width));
    if (field.current) ro.observe(field.current);
    // Merges by itself the first time it's in view, unless the visitor got there first.
    const io = new IntersectionObserver(([e]) => {
      if (e.isIntersecting) { io.disconnect(); setTimeout(() => { if (!touched.current) setMerged(true); }, 1100); }
    }, { threshold: 0.6 });
    if (field.current) io.observe(field.current);
    return () => { mo.disconnect(); ro.disconnect(); io.disconnect(); };
  }, []);

  useEffect(() => {
    const b = buttons.current[merged ? 1 : 0];
    if (b) setThumb({ x: b.offsetLeft, w: b.offsetWidth });
  }, [merged, width]);

  const n = apps.length;
  const tile = Math.max(64, Math.min(120, (width - 48) / n));
  const pane = { w: tile, h: Math.round(tile * 1.15) };
  const spread = Math.min(tile + 44, (width - tile) / (n - 1));
  const barH = Math.round(tile * 0.3);
  const choose = (m: boolean) => { touched.current = true; setMerged(m); };
  const ink = dark ? '#fff' : '#0d0d0d';
  const muted = dark ? 'rgba(255,255,255,.55)' : 'rgba(0,0,0,.45)';

  const centered = (w: number, h: number) => ({ position: 'absolute' as const, left: `calc(50% - ${w / 2}px)`, top: `calc(50% - ${h / 2}px)` });

  return (
    <div className="panel-stage goo-stage">
      <div className="goo-toggle" role="group">
        <span className="goo-thumb" style={{ translate: `${thumb.x}px 0`, width: thumb.w, opacity: thumb.w ? 1 : 0 }} />
        <button type="button" ref={(b) => { buttons.current[0] = b; }} aria-pressed={!merged} onClick={() => choose(false)}>{before}</button>
        <button type="button" ref={(b) => { buttons.current[1] = b; }} aria-pressed={merged} onClick={() => choose(true)}>{after}</button>
      </div>
      <div className="goo-field" ref={field}>
        <Liquid blur={7} contrast={20} fill={dark ? '#262626' : '#ffffff'}
          shadow={dark ? '0 2px 10px rgba(0,0,0,.5)' : '0 2px 6px rgba(0,0,0,.07), 0 14px 34px rgba(0,0,0,.07)'}
          style={{ position: 'absolute', inset: 0 }}>
          {/* The title bar: hidden in the middle until the panes snap together under it. */}
          <Liquid.Item x={0} y={merged ? -(pane.h / 2 + barH / 2) + 4 : 0} scale={merged ? 1 : 0.01} transition="bouncy" delay={merged ? 260 : 0}
            style={centered(pane.w * n, barH)}>
            <div className="goo-bar" style={{ width: pane.w * n, height: barH, opacity: merged ? 1 : 0, color: ink }}>
              <span className="goo-lights"><i /><i /><i /></span>
              <span className="goo-title"><img src="/icon.png" alt="" width={14} height={14} />Vibex</span>
            </div>
          </Liquid.Item>
          {apps.map((app, i) => {
            const offset = (i - (n - 1) / 2);
            return (
              <Liquid.Item key={app} transition="bouncy" delay={merged ? Math.abs(offset) * 60 : i * 40}
                x={merged ? offset * pane.w : offset * spread} y={merged ? 8 : (i % 2 ? 22 : -22)}
                style={centered(merged ? pane.w : tile, merged ? pane.h : tile)}>
                <div className="goo-app" style={{ width: merged ? pane.w : tile, height: merged ? pane.h : tile, color: ink, borderRadius: merged ? 6 : 26 }}>
                  <AppGlyph i={i} />
                  <span style={{ color: merged ? muted : ink }}>{app}</span>
                </div>
              </Liquid.Item>
            );
          })}
        </Liquid>
      </div>
    </div>
  );
}

function AppGlyph({ i }: { i: number }) {
  const s = { fill: 'none', stroke: 'currentColor', strokeWidth: 1.5, strokeLinecap: 'round' as const, strokeLinejoin: 'round' as const };
  const paths = [
    <><rect x="3" y="5" width="24" height="20" rx="4" {...s} /><path d="m8 12 4 3-4 3M14 19h6" {...s} /></>,
    <><rect x="9" y="3" width="12" height="24" rx="3" {...s} /><path d="M13 6h4" {...s} /></>,
    <><circle cx="15" cy="15" r="11" {...s} /><path d="m19 11-2.5 5.5L11 19l2.5-5.5L19 11Z" {...s} /></>,
    <><circle cx="9" cy="8" r="2.5" {...s} /><circle cx="9" cy="22" r="2.5" {...s} /><circle cx="21" cy="12" r="2.5" {...s} /><path d="M9 10.5v9M21 14.5c0 4-12 2-12 5" {...s} /></>,
    <><path d="M11 4h4v7h-4a3.5 3.5 0 0 1 0-7ZM15 4h4a3.5 3.5 0 0 1 0 7h-4V4ZM11 11h4v7h-4a3.5 3.5 0 0 1 0-7ZM11 18h4v3.5A3.5 3.5 0 1 1 11 18Z" {...s} /><circle cx="19" cy="14.5" r="3.5" {...s} /></>,
  ];
  return <svg viewBox="0 0 30 30" width={28} height={28} aria-hidden="true">{paths[i % paths.length]}</svg>;
}

export default (_el: HTMLElement, props: Props) => <Goo {...props} />;
