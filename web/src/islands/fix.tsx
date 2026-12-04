import { useEffect, useRef, useState } from 'react';
import { DistortionWave } from 'distortion-waves';
import { ThinkingOrb } from 'thinking-orbs';
import { PermitScreen } from '../phone';

type Step = { title: string; body: string; tool: string };
type Props = { steps: Step[]; button: string; again: string; flag: string; fixed: string };
const ORBS = ['working', 'searching', 'solving', 'composing'] as const;

// Claude goes round the loop step by step; on the last step the wave sweeps the broken screen away.
function FixDemo({ steps, button, again, flag, fixed }: Props) {
  const [step, setStep] = useState(-1);
  const [revealed, setRevealed] = useState(false);
  const timers = useRef<number[]>([]);
  const busy = step >= 0 && !revealed;
  useEffect(() => () => timers.current.forEach(clearTimeout), []);

  const run = () => {
    if (revealed) { setRevealed(false); setStep(-1); return; }
    timers.current.forEach(clearTimeout);
    timers.current = steps.map((_, i) => window.setTimeout(() => setStep(i), i * 1100));
    timers.current.push(window.setTimeout(() => { setRevealed(true); setStep(steps.length); }, steps.length * 1100));
  };

  return (
    <div className="fix">
      <div className="panel">
        <DistortionWave
          className="panel-stage fix-stage"
          revealed={revealed}
          palette="green"
          style={{ borderRadius: 14 }}
          revealedContent={<div className="fix-view after"><PermitScreen fixed flag={`✓ ${fixed}`} /></div>}
          overlay={
            <div className="fix-overlay">
              <button type="button" className="btn btn-primary" onClick={run} disabled={busy} style={{ opacity: busy ? 0.6 : 1 }}>
                {revealed ? again : button}
              </button>
            </div>
          }
        >
          <div className="fix-view"><PermitScreen fixed={false} flag={flag} /></div>
        </DistortionWave>
      </div>
      <div className="panel">
        <div className="steps">
          {steps.map((s, i) => {
            const state = step > i ? 'done' : step === i ? 'active' : 'idle';
            return (
              <div className="step" key={i} data-state={state}>
                <span className="mark">
                  {state === 'active' ? <span className="orb-slot"><ThinkingOrb state={ORBS[i]} size={20} theme="auto" /></span> : state === 'done' ? '✓' : i + 1}
                </span>
                <div><b>{s.title}</b><p>{s.body}</p><p><code>{s.tool}</code></p></div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}

export default (_el: HTMLElement, props: Props) => <FixDemo {...props} />;
