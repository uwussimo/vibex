// The Trails demo app, drawn in HTML as a plain iOS interface: no pictures, only system-style UI.
// Pure markup, so the server and the islands share it.

export type ScreenKind = 'list' | 'tap' | 'broken' | 'fixed' | 'done';

const TRAILS = [
  { name: 'Eagle Ridge', meta: '6.8 mi · Hard', tint: '#2f7d55', time: '22 min' },
  { name: 'Dusk Loop', meta: '3.1 mi · Easy', tint: '#c2703d', time: '8 min' },
  { name: 'Red Canyon', meta: '9.4 mi · Hard', tint: '#b5443b', time: '41 min' },
  { name: 'Lake Trail', meta: '4.0 mi · Moderate', tint: '#3d6fb5', time: '15 min' },
  { name: 'Pine Steps', meta: '2.2 mi · Easy', tint: '#6b5bb5', time: '12 min' },
];

const Peak = ({ color }: { color: string }) => (
  <svg viewBox="0 0 20 20" width="14" height="14" aria-hidden="true"><path d="M2 16 8 6l3 5 2-3 5 8H2Z" fill={color} /></svg>
);

function Status() {
  return (
    <div className="ios-status">
      <span>9:41</span>
      <span className="ios-icons"><i /><i /><i /><b /></span>
    </div>
  );
}

function List({ pressed }: { pressed?: boolean }) {
  return (
    <>
      <div className="ios-nav"><span className="ios-large">Trails</span></div>
      <div className="ios-search">Search trails</div>
      <div className="ios-seg"><span className="on">Nearby</span><span>Saved</span><span>Permits</span></div>
      <div className="ios-group">
        {TRAILS.map((t, i) => (
          <div className={pressed && i === 0 ? 'ios-cell pressed' : 'ios-cell'} key={t.name}>
            <span className="ios-badge" style={{ background: t.tint }}><Peak color="#fff" /></span>
            <span className="ios-cell-text"><b>{t.name}</b><small>{t.meta}</small></span>
            <span className="ios-dim">{t.time}</span>
          </div>
        ))}
      </div>
    </>
  );
}

function Permit({ fixed, flag }: { fixed: boolean; flag?: string }) {
  return (
    <>
      <div className="ios-nav"><span className="ios-back">‹ Trails</span></div>
      <div className="ios-title">Eagle Ridge</div>
      <div className="ios-trail-card">
        <span className="ios-badge lg" style={{ background: '#2f7d55' }}><Peak color="#fff" /></span>
        <div className="ios-stats"><span><b>6.8</b> mi</span><span><b>1,940</b> ft</span><span><b>4h</b> 10m</span></div>
      </div>
      <div className="ios-section">Permit</div>
      <div className="ios-group">
        <div className="ios-row"><span>Type</span><b>Day pass</b></div>
        <div className="ios-row"><span>Date</span><b>Sat, Nov 8</b></div>
        <div className="ios-row"><span>Hikers</span><b>2</b></div>
        <div className="ios-row"><span>Parking</span><b>Lot B</b></div>
        <div className="ios-row"><span>Total</span><b>$48.00</b></div>
      </div>
      {!fixed && <div className="ios-outline" />}
      {flag && <div className={fixed ? 'ios-flag ok' : 'ios-flag'}>{flag}</div>}
      <div className={fixed ? 'ios-pay fixed' : 'ios-pay broken'}>Pay $48</div>
    </>
  );
}

function Done() {
  return (
    <div className="ios-done">
      <span className="ios-check">✓</span>
      <b>Permit confirmed</b>
      <small>Eagle Ridge · Sat, Nov 8</small>
    </div>
  );
}

export function Screen({ kind, flag }: { kind: ScreenKind; flag?: string }) {
  return (
    <div className="ios">
      <Status />
      {kind === 'list' || kind === 'tap' ? <List pressed={kind === 'tap'} /> : kind === 'done' ? <Done /> : <Permit fixed={kind === 'fixed'} flag={flag} />}
    </div>
  );
}

/** An iPhone at its real width of 236 px, scaled to `scale`. */
export function Phone({ kind, flag, scale = 1, selected }: { kind: ScreenKind; flag?: string; scale?: number; selected?: boolean }) {
  const phone = (
    <div className={selected ? 'phone sel' : 'phone'} data-tilt={scale === 0.72 ? 6 : undefined}>
      <div className="island" />
      <div className="screen"><Screen kind={kind} flag={flag} /></div>
    </div>
  );
  if (scale === 1) return phone;
  return <div className="scaled" style={{ width: 236 * scale, height: 486 * scale }}><div style={{ transform: `scale(${scale})`, transformOrigin: 'top left' }}>{phone}</div></div>;
}

/** An iPad in landscape: the list beside the permit, at a small scale. */
export function Tablet({ scale = 1, kind = 'fixed' }: { scale?: number; kind?: ScreenKind }) {
  return (
    <div className="scaled" style={{ width: 460 * scale, height: 330 * scale }}>
      <div className="tablet" style={{ transform: `scale(${scale})`, transformOrigin: 'top left' }}>
        <div className="screen split">
          <div className="ios pane"><Status /><List /></div>
          <div className="ios pane"><div className="ios-status" /><Permit fixed={kind !== 'broken'} /></div>
        </div>
      </div>
    </div>
  );
}

// Kept for the call sites that only want the permit screen.
export const PermitScreen = ({ fixed, flag }: { fixed: boolean; flag?: string }) => <Phone kind={fixed ? 'fixed' : 'broken'} flag={flag} />;
