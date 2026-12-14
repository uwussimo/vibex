import contributors from './content/contributors.json';
import type { T } from './i18n';
import { REPO } from './shell';
import { Github } from './icons';

export type Person = { login: string; avatar: string; url: string };

/** GitHub serves avatars at any size; asking for 2× keeps them sharp on Retina without the full image. */
const sized = (avatar: string, px: number) => `${avatar}${avatar.includes('?') ? '&' : '?'}s=${px * 2}`;

function Avatar({ person, px }: { person: Person; px: number }) {
  return <img className="avatar" src={sized(person.avatar, px)} width={px} height={px} alt="" loading="lazy" decoding="async" />;
}

/** "a", "a and b", "a, b and c", in the page's language. */
function names(people: Person[], t: T) {
  const list = new Intl.ListFormat(t.lang === 'zh' ? 'zh-Hans' : t.lang, { type: 'conjunction' });
  return list.formatToParts(people.map((p) => p.login)).map((part, i) =>
    part.type === 'element'
      ? <a key={i} href={people.find((p) => p.login === part.value)?.url}>{part.value}</a>
      : <span key={i}>{part.value}</span>,
  );
}

/** Under a release, like GitHub's: who the notes thank, with their avatars. */
export function ReleaseContributors({ people, t }: { people: Person[]; t: T }) {
  if (!people.length) return null;
  return (
    <div className="log-contrib">
      <span className="log-contrib-label">{t.t('log.contributors')}</span>
      <span className="avatar-stack">
        {people.map((p) => <a key={p.login} href={p.url} title={p.login}><Avatar person={p} px={22} /></a>)}
      </span>
      <span className="log-contrib-names">{names(people, t)}</span>
    </div>
  );
}

/** "1 commit", "5 commits"; Russian and Uzbek forms come from the plural rules of the page's language. */
function commits(n: number, t: T) {
  const rule = new Intl.PluralRules(t.lang === 'zh' ? 'zh-Hans' : t.lang).select(n);
  const key = `contrib.commits_${rule}`;
  let text: string;
  try { text = t.t(key); } catch { text = t.t('contrib.commits_other'); }
  return text.replace('{n}', n.toLocaleString(t.lang === 'zh' ? 'zh-Hans' : t.lang));
}

/** Everyone whose commits are in Vibex, most commits first, as GitHub counts them. */
export function Contributors({ t }: { t: T }) {
  if (!contributors.length) return null;
  return (
    <section className="wrap section" id="contributors">
      <div className="section-head reveal">
        <span className="section-bar">{t.t('contrib.bar')}</span>
        <h2 className="section-title">{t.t('contrib.title')}</h2>
        <p className="section-sub">{t.t('contrib.sub')}</p>
      </div>
      <ul className="contrib-grid">
        {contributors.map((c) => (
          <li key={c.login} className="reveal">
            <a className="contrib-card" href={c.url}>
              <Avatar person={c} px={44} />
              <span className="contrib-text">
                <span className="contrib-login">{c.login}</span>
                <span className="contrib-commits">{commits(c.commits, t)}</span>
              </span>
            </a>
          </li>
        ))}
      </ul>
      <p className="contrib-cta">
        <a className="btn btn-secondary btn-sm" href={`${REPO}/pulls`}><Github />{t.t('contrib.cta')}</a>
      </p>
    </section>
  );
}
