import { marked } from 'marked';
import releases from './content/releases.json';
import type { T } from './i18n';
import { Island, REPO } from './shell';
import { Apple, Github } from './icons';

const day = (iso: string) => new Date(iso).toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric', timeZone: 'UTC' });
const slug = (tag: string) => tag.replace(/[^a-z0-9.]+/gi, '-');

export function Changelog({ t }: { t: T }) {
  return (
    <main id="main" className="wrap changelog">
      <header className="log-head">
        <span className="section-bar">GitHub</span>
        <h1 className="section-title">{t.t('log.title')}</h1>
        <p className="section-sub">{t.t('log.sub')}</p>
      </header>
      <ol className="log">
        {releases.map((r, i) => (
          <li className="log-entry" id={slug(r.tag)} key={r.tag}>
            <div className="log-meta">
              <a className="log-tag" href={`#${slug(r.tag)}`}>{r.tag}</a>
              <time dateTime={r.date}>{day(r.date)}</time>
              {i === 0 && <span className="log-latest">Latest</span>}
            </div>
            <div className="log-body">
              <h2>{r.name}</h2>
              <div className="prose" dangerouslySetInnerHTML={{ __html: marked.parse(r.body, { async: false }) as string }} />
              <div className="log-actions">
                {i === 0 && r.dmg && (
                  <Island name="beam" className="beam-btn" props={{ size: 'sm', borderRadius: 26 }}>
                    <a className="btn btn-primary btn-sm" href={r.dmg}><Apple />{t.t('log.download')} {r.tag}</a>
                  </Island>
                )}
                <a className="btn btn-secondary btn-sm" href={r.url}><Github />GitHub</a>
              </div>
            </div>
          </li>
        ))}
      </ol>
      <p className="log-more"><a href={`${REPO}/releases`}>{t.t('log.all')} →</a></p>
    </main>
  );
}
