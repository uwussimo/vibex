import { useEffect, useState } from 'react';
import { ThinkingOrb } from 'thinking-orbs';
import { VoiceBeam } from 'voice-glow';
import { Phone, type ScreenKind } from '../phone';
import { Up } from '../icons';

type Props = { ask: string; launched: string; edge: string; fits: string; working: string; prompt: string; elapsed: string; done: string };

// The hero plays the loop in real time: each tool call shows up as it runs, with how long it took,
// and the phone changes with it. Then it holds on the result and starts again.
const STEPS = [
  { at: 300, took: 2200, tool: 'vibex_run', arg: '', result: 'launched', screen: 'list' },
  { at: 2700, took: 400, tool: 'simulator_tap_element', arg: '"Eagle Ridge"', result: '', screen: 'tap', after: 'broken' },
  { at: 3300, took: 300, tool: 'simulator_find', arg: '"Pay"', result: 'edge', screen: 'broken' },
  { at: 3800, took: 900, tool: 'Edit', arg: 'PermitView.swift', result: 'diff', screen: 'broken' },
  { at: 4900, took: 1700, tool: 'vibex_run', arg: '', result: 'rebuilt', screen: 'broken', after: 'fixed' },
  { at: 6800, took: 600, tool: 'simulator_screenshot', arg: 'iPhone SE', result: 'fits', screen: 'fixed' },
] as const;
const END = 7600;
const HOLD = 5200;

const level = () => 0.25 + 0.2 * Math.sin(performance.now() / 420) + 0.12 * Math.sin(performance.now() / 170);

function Hero(p: Props) {
  const [now, setNow] = useState(0);
  const reduced = matchMedia('(prefers-reduced-motion: reduce)').matches;

  useEffect(() => {
    if (reduced) { setNow(END); return; }
    let start = performance.now();
    let frame = 0;
    const tick = (t: number) => {
      let elapsed = t - start;
      if (elapsed > END + HOLD) { start = t; elapsed = 0; }
      setNow(elapsed);
      frame = requestAnimationFrame(tick);
    };
    frame = requestAnimationFrame(tick);
    return () => cancelAnimationFrame(frame);
  }, [reduced]);

  const shown = STEPS.filter((s) => now >= s.at);
  const running = STEPS.find((s) => now >= s.at && now < s.at + s.took);
  const last = [...STEPS].reverse().find((s) => now >= s.at);
  const screen: ScreenKind = !last ? 'list' : now >= last.at + last.took && 'after' in last ? last.after : last.screen;
  const done = now >= END;
  const clock = (Math.min(now, END) / 1000).toFixed(1);

  const result = (s: (typeof STEPS)[number]) => {
    switch (s.result) {
      case 'launched': return <> → {p.launched}</>;
      case 'edge': return <> → <span className="bad">y 921 + 50 &gt; 844, {p.edge}</span></>;
      case 'diff': return <> <span className="ok">+3 −1</span></>;
      case 'rebuilt': return null;
      case 'fits': return <> → <span className="ok">{p.fits}</span></>;
      default: return null;
    }
  };

  return (
    <>
      <div className="term">
        <div className="term-clock" aria-hidden="true"><span className={done ? 'ok' : ''}>{clock}s</span> {p.elapsed}</div>
        <div className="line you">{p.ask}</div>
        {shown.map((s, i) => {
          const finished = now >= s.at + s.took;
          return (
            <div className="line tool step-in" key={i}>
              <span className={finished ? 'dot done' : 'dot'}>●</span> <b>{s.tool}</b> {s.arg}{finished && result(s)}
              {finished && <span className="took">{(s.took / 1000).toFixed(1)}s</span>}
            </div>
          );
        })}
        {done ? (
          <div className="line done-line step-in"><span className="ok">✓</span> {p.done} <b>{(END / 1000).toFixed(1)} s</b></div>
        ) : (
          <div className="working">
            <span className="orb-slot"><ThinkingOrb state={running?.tool === 'Edit' ? 'composing' : running?.tool === 'simulator_find' ? 'searching' : 'working'} size={20} theme="auto" /></span>
            {p.working}
          </div>
        )}
        <div className="prompt-wrap">
          <VoiceBeam type="pill" theme={document.documentElement.dataset.theme === 'dark' ? 'dark' : 'light'} level={level as any} active={!done}>
            <div className="prompt">{p.prompt}<span className="send"><Up /></span></div>
          </VoiceBeam>
        </div>
      </div>
      <div className="sim-pane"><Phone kind={screen} flag={screen === 'broken' && now >= STEPS[2].at + STEPS[2].took ? '77 pt' : screen === 'fixed' ? '✓' : undefined} /></div>
    </>
  );
}

export default (_el: HTMLElement, props: Props) => <Hero {...props} />;
