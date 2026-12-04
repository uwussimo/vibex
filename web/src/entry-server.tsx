import { renderToString } from 'react-dom/server';
import { LANGS, translator, checkStrings, type Lang } from './i18n';
import { Nav, Footer } from './shell';
import { Landing } from './Landing';
import { Docs, pages, docPath } from './docs';
import { Changelog } from './changelog';

checkStrings();

const SITE = 'https://vibex.cc';
const langs = Object.keys(LANGS) as Lang[];
const landingRoute = (l: Lang) => LANGS[l].path.replace(/^\//, '');
export const routes = [...langs.map(landingRoute), ...pages.map((p) => docPath(p).replace(/^\//, '')), 'changelog/'];

// Sends a first visit to the page in the browser's language, the way the app picks its own; a choice made
// in the language menu wins. zh-Hant and Cyrillic Uzbek stay on English, since the site has neither.
const REDIRECT = `<script>(()=>{try{if(localStorage.getItem('vibex-lang'))return}catch(e){return}
const to={ru:'/ru/',uz:'/uz/',es:'/es/',zh:'/zh/'};
for(const l of navigator.languages||[navigator.language||'']){const p=l.toLowerCase().split('-');
if(p[0]==='en')return;
if(p[0]==='zh'&&p.some(x=>['hant','tw','hk','mo'].includes(x)))continue;
if(p[0]==='uz'&&p.includes('cyrl'))continue;
if(to[p[0]]){location.replace(to[p[0]]+location.hash);return}}})()</script>`;
const THEME = `<script>(()=>{let t;try{t=localStorage.getItem('vibex-theme')}catch(e){}
if(!t)t=matchMedia('(prefers-color-scheme: dark)').matches?'dark':'light';document.documentElement.dataset.theme=t})()</script>`;

const esc = (s: string) => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;');

export function render(route: string) {
  const path = `/${route}`;
  const doc = pages.find((p) => docPath(p) === path);
  const log = path === '/changelog/';
  const lang = doc || log ? 'en' : langs.find((l) => LANGS[l].path === path)!;
  const t = translator(lang);
  const title = doc ? `${doc.title} · Vibex docs` : log ? 'Changelog · Vibex' : t.plain('meta.title');
  const description = doc ? doc.description : log ? t.plain('log.sub') : t.plain('meta.description');
  const langPath = (l: Lang) => LANGS[l].path;
  const head = [
    `<title>${esc(title)}</title>`,
    `<meta name="description" content="${esc(description)}">`,
    `<link rel="canonical" href="${SITE}${path}">`,
    `<meta property="og:type" content="website">`,
    `<meta property="og:url" content="${SITE}${path}">`,
    `<meta property="og:title" content="${esc(doc ? title : t.plain('meta.og_title'))}">`,
    `<meta property="og:description" content="${esc(doc ? description : t.plain('meta.og_description'))}">`,
    `<meta property="og:image" content="${SITE}/og.png?v=3">`,
    `<meta property="og:image:width" content="2400"><meta property="og:image:height" content="1260">`,
    `<meta name="twitter:card" content="summary_large_image"><meta name="twitter:image" content="${SITE}/og.png?v=3">`,
    `<meta property="og:locale" content="${LANGS[lang].locale}">`,
    `<meta name="theme-color" content="#fdfdfd" media="(prefers-color-scheme: light)">`,
    `<meta name="theme-color" content="#121212" media="(prefers-color-scheme: dark)">`,
    ...(doc || log ? [] : [...langs.map((l) => `<link rel="alternate" hreflang="${LANGS[l].html}" href="${SITE}${LANGS[l].path}">`), `<link rel="alternate" hreflang="x-default" href="${SITE}/">`]),
    THEME,
    ...(path === '/' ? [REDIRECT] : []),
  ].join('\n');
  const html = renderToString(
    <>
      <a className="skip-link" href="#main">Skip to content</a>
      <Nav t={t} current={doc ? 'docs' : log ? 'log' : 'home'} langPath={langPath} />
      {doc ? <Docs page={doc} t={t} /> : log ? <Changelog t={t} /> : <Landing t={t} />}
      <Footer t={t} langPath={langPath} />
    </>,
  );
  return { lang: LANGS[lang].html, head, html };
}
