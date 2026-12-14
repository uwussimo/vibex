import type { T } from './i18n';
import { Island, INSTALL, REPO } from './shell';
import { CopyButton, glyph, act, Apple, Book, Up, Github } from './icons';
import { PermitScreen, Phone, Tablet } from './phone';
import { Contributors } from './contributors';

const ACT_LABELS: Record<string, string> = { terminal: 'Terminal', simulator: 'Simulator', browser: 'Browser', design: 'Design', qa: 'QA', files: 'Files', git: 'Git', skills: 'Skills', mcp: 'MCP', servers: 'Servers' };
const WHY_ICONS = ['eye', 'browser', 'devices', 'check', 'design', 'diff', 'bell', 'moon', 'gauge'];

const LOGOS = ['claude', 'openai', 'xcode', 'swift', 'apple', 'react', 'nextjs', 'vitejs', 'nodejs', 'npm', 'git', 'github', 'figma', 'playwright', 'docker', 'postgresql', 'supabase', 'sentry', 'linear', 'notion', 'slack', 'python', 'chrome', 'vscode'];

function Head({ id, bar, title, sub, t }: { id?: string; bar: string; title: string; sub?: string; t: T }) {
  return (
    <div className="section-head reveal" id={id}>
      <span className="section-bar">{t.t(bar)}</span>
      <h2 className="section-title" {...t.html(title)} />
      {sub && <p className="section-sub" {...t.html(sub)} />}
    </div>
  );
}

function Hero({ t }: { t: T }) {
  return (
    <>
      <section className="wrap header">
        <span className="hero-badge">
          <Island as="span" className="orb-slot" name="orb" props={{ state: 'working', size: 20 }} />
          {t.t('hero.eyebrow')}
        </span>
        <h1 className="title"><span {...t.html('hero.title')} /> <Island as="span" className="title-metal" name="metal" props={{ text: t.plain('hero.title_metal') }}>{t.plain('hero.title_metal')}</Island></h1>
        <p className="subtitle" {...t.html('hero.sub')} />
        <div className="cta-row">
          <Island name="beam" className="beam-btn" props={{ size: 'sm', borderRadius: 26 }}>
            <a className="btn btn-primary" data-magnetic="" href="#download"><Apple />{t.t('hero.download')}</a>
          </Island>
          <a className="btn btn-secondary" href="/docs/"><Book />{t.t('start.docs')}</a>
        </div>
        <div className="install-chip">
          <code><b>curl</b> -fsSL https://vibex.cc/install.sh | sh</code>
          <CopyButton text={INSTALL} label={t.plain('ui.copy')} done={t.plain('ui.copied')} />
        </div>
        <p className="fine">{t.t('hero.fine')}</p>
      </section>
      <div className="wrap">
        <Island name="beam" className="hero-stage reveal" props={{ size: 'md', borderRadius: 20, strength: 0.7 }}>
          <div className="window" data-tilt="1.2" data-lift="0" role="img" aria-label={t.plain('action.label')}>
            <div className="window-bar">
              <div className="lights"><i /><i /><i /></div>
              <div className="tabs">
                <span className="tab on">{act.terminal}trails</span>
                <span className="tab">{act.terminal}zsh</span>
              </div>
              <div className="tabs right">
                <span className="tab on">{act.simulator}iPhone 17 Pro</span>
                <span className="tab">{act.browser}localhost:5173</span>
              </div>
              <span className="run"><i />Run</span>
            </div>
            <div className="window-body">
              <div className="activity">
                {(['terminal', 'simulator', 'browser', 'design', 'qa', 'files', 'git', 'skills', 'mcp', 'servers'] as const).map((k, i) => (
                  <span key={k} className={i === 0 ? 'act on' : 'act'}>{act[k]}<small>{ACT_LABELS[k]}</small></span>
                ))}
                <span className="act end">{act.usage}<small>Usage</small></span>
              </div>
              <Island name="hero" className="hero-play" props={{ ask: t.plain('action.ask'), launched: t.plain('code.launched'), edge: t.plain('code.edge'), fits: t.plain('code.fits'), working: t.plain('win.working'), prompt: t.plain('win.prompt'), elapsed: t.plain('demo.elapsed'), done: t.plain('demo.done') }}>
                <div className="term">
                <div className="line you">{t.t('action.ask')}</div>
                <div className="line tool">● <b>vibex_run</b> → {t.t('code.launched')}</div>
                <div className="line tool">● <b>simulator_tap_element</b> "Eagle Ridge"</div>
                <div className="line tool">● <b>simulator_find</b> "Pay" → <span className="bad">y 921 + 50 &gt; 844, {t.t('code.edge')}</span></div>
                <div className="line tool">● <b>Edit</b> PermitView.swift <span className="ok">+3 −1</span></div>
                <div className="line tool">● <b>simulator_screenshot</b> iPhone SE → <span className="ok">{t.t('code.fits')}</span></div>
                <div className="line">{t.t('code.done')}</div>
                <div className="working">
                  <Island as="span" className="orb-slot" name="orb" props={{ state: 'searching', size: 20 }} />
                  {t.t('win.working')}
                </div>
                <div className="prompt-wrap">
                  <Island name="voice" props={{}}>
                    <div className="prompt">{t.t('win.prompt')}<span className="send"><Up /></span></div>
                  </Island>
                </div>
              </div>
              <div className="sim-pane"><PermitScreen fixed /></div>
              </Island>
            </div>
          </div>
        </Island>
      </div>
    </>
  );
}

function Logos({ t }: { t: T }) {
  const row = LOGOS.map((l) => <img key={l} src={`/logos/${l}.svg`} alt={l} height={22} loading="lazy" />);
  return (
    <section className="wrap logos">
      <p className="eyebrow">{t.t('logos.eyebrow')}</p>
      <div className="marquee"><div className="marquee-track">{row}{row.map((r, i) => <img key={`b${i}`} {...r.props} alt="" aria-hidden="true" />)}</div></div>
    </section>
  );
}

function Fix({ t }: { t: T }) {
  const steps = [0, 1, 2, 3].map((i) => ({ title: t.plain(`action.n${i}_title`), body: t.plain(`action.n${i}`) }));
  const tools = ['vibex_run', 'simulator_tap_element', 'simulator_find', 'Edit'];
  const props = { steps: steps.map((s, i) => ({ ...s, tool: tools[i] })), button: t.plain('fix.button'), again: t.plain('fix.again'), flag: t.plain('action.flag'), fixed: t.plain('action.fixed') };
  return (
    <section className="wrap section" id="features">
      <Head bar="fix.bar" title="fix.title" sub="fix.sub" t={t} />
      <Island name="fix" props={props} className="reveal">
        <div className="fix">
          <div className="panel"><div className="panel-stage fix-stage"><div className="fix-view"><PermitScreen fixed={false} flag={props.flag} /></div></div></div>
          <div className="panel"><div className="steps">
            {props.steps.map((s, i) => (
              <div className="step" key={i} data-state="done"><span className="mark">{i + 1}</span><div><b>{s.title}</b><p>{s.body}</p></div></div>
            ))}
          </div></div>
        </div>
      </Island>
    </section>
  );
}

function Goo({ t }: { t: T }) {
  const apps = ['Terminal', 'Simulator', 'Safari', 'GitHub Desktop', 'Figma'];
  return (
    <section className="wrap section">
      <Head bar="goo.bar" title="goo.title" sub="goo.sub" t={t} />
      <div className="panel reveal">
        <Island name="goo" props={{ apps, before: t.plain('goo.before'), after: t.plain('goo.after') }}>
          <div className="panel-stage"><div className="goo-static">{apps.map((a) => <div className="goo-app" key={a}>{a}</div>)}</div></div>
        </Island>
      </div>
    </section>
  );
}

function Why({ t }: { t: T }) {
  return (
    <section className="wrap section" id="why">
      <Head bar="why.bar" title="why.title" sub="why.sub" t={t} />
      <div className="versus reveal" role="table" aria-label={t.plain('why.table')}>
        <div className="vs-row vs-head" role="row"><span role="columnheader" /><span className="a" role="columnheader">{t.t('why.col_terminal')}</span><span className="b" role="columnheader">{t.t('why.col_vibex')}</span></div>
        {[1, 2, 3, 4, 5, 6, 7, 8, 9].map((i) => (
          <div className="vs-row" role="row" key={i}>
            <span className="k" role="rowheader"><span className="vs-ic">{act[WHY_ICONS[i - 1]]}</span>{t.t(`why.r${i}`)}</span>
            <span className="a" role="cell" {...t.html(`why.r${i}a`)} />
            <span className="b" role="cell" {...t.html(`why.r${i}b`)} />
          </div>
        ))}
      </div>
    </section>
  );
}

function Card({ t, title, sub, prompt, children }: { t: T; title: string; sub: string; prompt: string; children: React.ReactNode }) {
  return (
    <article className="card reveal" data-tilt="3">
      <div className="card-stage"><div className="card-pop">{children}</div></div>
      <div className="card-meta"><span className="card-title">{t.t(title)}</span><span className="card-subtitle" title={t.plain(sub)}>{t.plain(sub)}</span></div>
      <CopyButton text={t.plain(prompt)} label={t.plain('card.copy')} done={t.plain('card.copied')} tip />
    </article>
  );
}

function Surfaces({ t }: { t: T }) {
  return (
    <section className="wrap section">
      <Head bar="surfaces.bar" title="surfaces.title" sub="surfaces.sub" t={t} />
      <div className="cards">
        <Card t={t} title="surfaces.sim" sub="surfaces.sim_p" prompt="p.sim"><div style={{ marginTop: 70 }}><Phone kind="list" scale={0.62} /></div></Card>
        <Card t={t} title="surfaces.browser" sub="surfaces.browser_p" prompt="p.browser">
          <div className="mini-win" style={{ width: 250 }}>
            <div className="bar"><i /><i /><i /><span className="url">localhost:5173/checkout</span></div>
            <div className="content">
              <span>› browser_click "Place order"</span>
              <span className="err">POST /api/orders 500</span>
              <span className="err">TypeError: total is undefined</span>
              <span className="okl">✓ fixed, 201 Created</span>
            </div>
          </div>
        </Card>
        <Card t={t} title="surfaces.review" sub="surfaces.review_p" prompt="p.review">
          <div className="diff" style={{ width: 260 }}>
            <div className="f">PermitView.swift</div>
            <div className="l">  VStack(spacing: 16) {'{'}</div>
            <div className="l del">-   .frame(height: 720)</div>
            <div className="l add">+   ScrollView {'{'} details {'}'}</div>
            <div className="l add">+   .safeAreaInset(edge: .bottom)</div>
            <div className="l">  {'}'}</div>
          </div>
        </Card>
        <Card t={t} title="surfaces.devices" sub="surfaces.devices_p" prompt="p.devices">
          <div className="devices-row">
            <Phone kind="broken" scale={0.27} />
            <Phone kind="fixed" scale={0.33} />
            <Tablet scale={0.27} />
          </div>
        </Card>
        <Card t={t} title="surfaces.compare" sub="surfaces.compare_p" prompt="p.compare">
          <div className="compare">
            <div className="side"><Phone kind="broken" scale={0.62} /></div>
            <div className="side after"><Phone kind="fixed" scale={0.62} /></div>
            <span className="lbl" style={{ left: 14 }}>{t.t('surfaces.before')}</span>
            <span className="lbl" style={{ right: 14 }}>{t.t('surfaces.after')}</span>
            <span className="divider" />
          </div>
        </Card>
        <Card t={t} title="surfaces.servers" sub="surfaces.servers_p" prompt="p.servers">
          <div className="servers-list">
            <div className="srv"><i />staging<small>deploy@10.0.4.12</small></div>
            <div className="srv"><i />production<small>deploy@prod-1</small></div>
            <div className="srv"><i style={{ background: 'var(--text-faint)' }} />db-backup<small>root@backup</small></div>
            <span className="touchid">☉ {t.t('surfaces.touch')}</span>
          </div>
        </Card>
      </div>
    </section>
  );
}

function QA({ t }: { t: T }) {
  return (
    <section className="wrap section" id="qa">
      <Head bar="nav.features" title="qa.title" sub="qa.sub" t={t} />
      <div className="qa reveal">
        <div className="panel"><div className="panel-stage" style={{ height: '100%' }}>
          <div className="yaml">
            <span className="k">appId</span>: <span className="s">com.example.trails</span>{'\n'}
            <span className="k">name</span>: <span className="s">Buy a permit</span>{'\n'}---{'\n'}
            - <span className="k">launchApp</span>{'\n'}
            - <span className="k">tapOn</span>: <span className="s">"Eagle Ridge"</span>{'\n'}
            - <span className="k">tapOn</span>: <span className="s">"Buy permit"</span>{'\n'}
            - <span className="k">inputText</span>: <span className="s">"Ada"</span>{'\n'}
            - <span className="k">hideKeyboard</span>{'\n'}
            <span className="x">- <span className="k">tapOn</span>: <span className="s">"Pay $48"</span></span>{'\n'}
            - <span className="k">assertVisible</span>: <span className="s">"Confirmed"</span>
          </div>
        </div></div>
        <div className="panel"><div className="qa-results">
          <div className="qa-summary"><span>vibex-qa/flows/buy-permit.yaml</span><span className="pill">{t.t('qa.summary')}</span></div>
          <div className="qa-devs">
            <div className="qa-dev" data-fail=""><div className="shot"><Phone kind="broken" scale={0.4} /></div><b>iPhone SE</b><span className="st">{t.t('qa.step')}</span></div>
            <div className="qa-dev"><div className="shot"><Phone kind="done" scale={0.4} /></div><b>iPhone 17 Pro</b><span className="st">{t.t('qa.passed')}</span></div>
            <div className="qa-dev"><div className="shot"><Tablet kind="done" scale={0.26} /></div><b>iPad Air</b><span className="st">{t.t('qa.passed2')}</span></div>
          </div>
          <div className="why-fail">
            <Island as="span" className="orb-slot" name="orb" props={{ state: 'solving', size: 20 }} />
            <div><p>{t.t('qa.explain')}</p><button className="btn btn-primary btn-sm" type="button">{t.t('qa.fix')}</button></div>
          </div>
        </div></div>
      </div>
      <div className="minis">
        {[['yaml', 'qa.m1'], ['grid', 'qa.m2'], ['wrench', 'qa.m3']].map(([g, k]) => (
          <div className="mini reveal" data-tilt="2" key={k}><div className="ic">{glyph[g]}</div><h3>{t.t(k)}</h3><p {...t.html(`${k}_p`)} /></div>
        ))}
      </div>
    </section>
  );
}

function Design({ t }: { t: T }) {
  return (
    <section className="wrap section" id="design">
      <Head bar="nav.design" title="design.title" sub="design.sub" t={t} />
      <div className="panel reveal">
        <div className="panel-stage canvas" role="img" aria-label={t.plain('design.canvas')}>
          <div className="canvas-tools"><span>Trails</span><span>{t.t('design.screens')}</span></div>
          <Phone kind="list" scale={0.72} />
          <Phone kind="fixed" scale={0.72} selected />
          <Phone kind="done" scale={0.72} />
          <div className="canvas-build"><Island name="beam" className="beam-btn" props={{ size: 'sm', borderRadius: 26, colorVariant: 'ocean' }}><span className="btn btn-primary btn-sm">{t.t('design.build')}</span></Island></div>
        </div>
      </div>
      <div className="minis">
        <div className="mini reveal" data-tilt="2"><div className="ic">{glyph.layers}</div><h3>{t.t('design.m1')}</h3><p {...t.html('design.m1_p')} /></div>
        <div className="mini reveal" data-tilt="2"><div className="ic">{glyph.cursor}</div><h3>{t.t('design.m2')}</h3><p {...t.html('design.m2_p')} /></div>
        <div className="mini reveal" data-tilt="2"><div className="ic">{glyph.hammer}</div><h3>{t.t('design.build')}</h3><p {...t.html('design.m3_p')} /></div>
      </div>
    </section>
  );
}

function Rest({ t }: { t: T }) {
  const items: [string, string][] = [['bell', 'approvals'], ['cup', 'awake'], ['gauge', 'usage'], ['play', 'run'], ['puzzle', 'skills'], ['command', 'palette'], ['agents', 'agents'], ['contrast', 'look'], ['globe', 'lang']];
  return (
    <section className="wrap section">
      <Head bar="rest.bar" title="rest.title" sub="rest.sub" t={t} />
      <div className="minis">
        {items.map(([g, k]) => (
          <div className="mini reveal" data-tilt="2" key={k}><div className="ic">{glyph[g]}</div><h3>{t.t(`rest.${k}`)}</h3><p {...t.html(`rest.${k}_p`)} /></div>
        ))}
      </div>
    </section>
  );
}

function Start({ t }: { t: T }) {
  return (
    <section className="wrap section" id="download">
      <Head bar="start.bar" title="start.title" t={t} />
      <div className="steps3">
        {[1, 2, 3].map((i) => (
          <div className="step-card reveal" data-tilt="2" key={i}>
            <span className="n">{i}</span><h3>{t.t(`start.s${i}`)}</h3><p {...t.html(`start.s${i}_p`)} />
            {i === 1 && <div className="install-chip" style={{ marginTop: 8 }}><code>curl -fsSL vibex.cc/install.sh | sh</code><CopyButton text={INSTALL} label={t.plain('ui.copy')} done={t.plain('ui.copied')} /></div>}
          </div>
        ))}
      </div>
    </section>
  );
}

function OpenSource({ t }: { t: T }) {
  return (
    <section className="wrap section">
      <div className="oss">
        <div className="mini reveal" data-tilt="2">
          <span className="section-bar">{t.t('oss.bar')}</span>
          <h3 style={{ marginTop: 12 }}>{t.t('oss.title')}</h3>
          <p {...t.html('oss.sub')} />
          <ul><li>{t.t('oss.t1')}</li><li>{t.t('oss.t2')}</li><li>{t.t('oss.t3')}</li></ul>
          <a className="btn btn-secondary btn-sm" style={{ marginTop: 18 }} href={REPO}><Github />{t.t('oss.star')}</a>
        </div>
        <div className="mini reveal" data-tilt="2">
          <h3 style={{ fontSize: 15 }}>{t.t('oss.before')}</h3>
          <ul className="warn">{[1, 2, 3, 4].map((i) => <li key={i} {...t.html(`oss.b${i}`)} />)}</ul>
        </div>
      </div>
    </section>
  );
}

function Faq({ t }: { t: T }) {
  const qs = ['diff', 'free', 'change', 'need', 'first', 'codex', 'run', 'lang', 'privacy', 'update'];
  return (
    <section className="wrap section">
      <div className="section-head"><h2 className="section-title">{t.t('faq.title')}</h2></div>
      <div className="faq">
        {qs.map((q, i) => (
          <details key={q} open={i === 0}><summary>{t.t(`faq.q_${q}`)}</summary><p {...t.html(`faq.a_${q}`)} /></details>
        ))}
      </div>
    </section>
  );
}

function Final({ t }: { t: T }) {
  return (
    <section className="wrap">
      <div className="final reveal" data-tilt="0.8" data-lift="0">
        <Island name="ring" className="ring-slot" props={{}} />
        <h2>{t.t('final.title')}</h2>
        <p>{t.t('final.sub')}</p>
        <div className="install-chip"><code><b>curl</b> -fsSL https://vibex.cc/install.sh | sh</code><CopyButton text={INSTALL} label={t.plain('ui.copy')} done={t.plain('ui.copied')} /></div>
        <p className="fine" {...t.html('final.dmg')} />
      </div>
    </section>
  );
}

export function Landing({ t }: { t: T }) {
  return (
    <main id="main">
      <Hero t={t} />
      <Logos t={t} />
      <Fix t={t} />
      <Goo t={t} />
      <Why t={t} />
      <Surfaces t={t} />
      <QA t={t} />
      <Design t={t} />
      <Rest t={t} />
      <Start t={t} />
      <OpenSource t={t} />
      <Contributors t={t} />
      <Faq t={t} />
      <Final t={t} />
    </main>
  );
}
