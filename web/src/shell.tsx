import type { ReactNode } from 'react';
import { LANGS, type Lang, type T } from './i18n';
import { Github, Sun, Moon, Globe, Apple } from './icons';

export const REPO = 'https://github.com/uwussimo/vibex';
export const INSTALL = 'curl -fsSL https://vibex.cc/install.sh | sh';

/** A spot the browser fills with a Libraries.dev component. What's inside is the server's stand-in, shown
    until the component mounts and kept if scripts never run. */
export function Island({ name, props, children, as: Tag = 'div', className }: { name: string; props?: object; children?: ReactNode; as?: 'div' | 'span'; className?: string }) {
  return <Tag className={className} data-island={name} data-props={props ? JSON.stringify(props) : undefined}>{children}</Tag>;
}

export function Nav({ t, current, langPath }: { t: T; current: 'home' | 'docs' | 'log'; langPath: (l: Lang) => string }) {
  const home = LANGS[t.lang].path;
  return (
    <header className="site-nav">
      <div className="wrap site-nav-inner">
        <div className="site-nav-left">
          <a className="brand" href={home} aria-label="Vibex">
            <img src="/icon.png" alt="" width={24} height={24} />
            <span className="brand-word">Vibex</span>
          </a>
          <nav className="site-nav-menu" aria-label={t.plain('nav.label')}>
            <a className="nav-pill" href={`${home}#features`}>{t.t('nav.features')}</a>
            <a className="nav-pill hide-md" href={`${home}#why`}>{t.t('nav.why')}</a>
            <a className="nav-pill hide-md" href={`${home}#design`}>{t.t('nav.design')}</a>
            <a className="nav-pill" href="/docs/" aria-current={current === 'docs' ? 'page' : undefined}>{t.t('nav.docs')}</a>
            <a className="nav-pill" href="/changelog/" aria-current={current === 'log' ? 'page' : undefined}>{t.t('nav.changelog')}</a>
          </nav>
        </div>
        <div className="site-nav-right">
          <div className="lang" data-lang-menu>
            <button type="button" className="icon-btn-pill" aria-haspopup="menu" aria-expanded="false" aria-label={t.plain('nav.language')}>
              <Globe /><span>{LANGS[t.lang].label}</span>
            </button>
            <div className="lang-menu" role="menu">
              {(Object.keys(LANGS) as Lang[]).map((l) => (
                <a key={l} role="menuitem" href={langPath(l)} hrefLang={LANGS[l].html} lang={LANGS[l].html} data-lang={l} aria-current={l === t.lang ? 'true' : undefined}>
                  {LANGS[l].name}<small>{LANGS[l].label}</small>
                </a>
              ))}
            </div>
          </div>
          <button type="button" className="icon-btn-pill square theme-toggle" data-theme-toggle aria-label="Light or dark"><Sun /><Moon /></button>
          <a className="icon-btn-pill square" href={REPO} aria-label={t.plain('nav.star')}><Github /></a>
          <a className="btn btn-primary btn-sm" href={`${home}#download`}><Apple /><span className="nav-download-label">{t.t('nav.download')}</span></a>
        </div>
      </div>
    </header>
  );
}

export function Footer({ t, langPath }: { t: T; langPath: (l: Lang) => string }) {
  const home = LANGS[t.lang].path;
  return (
    <footer className="wrap footer">
      <div className="footer-top">
        <div className="footer-brand">
          <a className="brand" href={home}><img src="/icon.png" alt="" width={24} height={24} /><span className="brand-word">Vibex</span></a>
          <p>{t.t('foot.tagline')}</p>
        </div>
        <div className="footer-cols">
          <div className="footer-col">
            <h4>{t.t('foot.product')}</h4>
            <a href={`${home}#features`}>{t.t('nav.features')}</a>
            <a href="/docs/">{t.t('foot.docs')}</a>
            <a href={`${home}#download`}>{t.t('foot.download')}</a>
          </div>
          <div className="footer-col">
            <h4>{t.t('foot.project')}</h4>
            <a href={REPO}>GitHub</a>
            <a href="/changelog/">{t.t('nav.changelog')}</a>
            <a href={`${REPO}/issues`}>{t.t('foot.issues')}</a>
          </div>
          <div className="footer-col">
            <h4>{t.t('nav.language')}</h4>
            {(Object.keys(LANGS) as Lang[]).map((l) => (
              <a key={l} href={langPath(l)} hrefLang={LANGS[l].html} lang={LANGS[l].html} data-lang={l} aria-current={l === t.lang ? 'true' : undefined}>{LANGS[l].name}</a>
            ))}
          </div>
        </div>
      </div>
      <div className="footer-bottom">© 2026 Vibex · MIT · Effects from <a href="https://libraries.dev">Libraries.dev</a></div>
    </footer>
  );
}
