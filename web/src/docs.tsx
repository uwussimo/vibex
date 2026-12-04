import { marked } from 'marked';
import tools from './content/tools.json';
import type { T } from './i18n';
import { Menu } from './icons';

const files = import.meta.glob('./docs/*.md', { query: '?raw', import: 'default', eager: true }) as Record<string, string>;
const GROUPS = ['Getting started', 'Workspace', 'Agents', 'Reference'];

export interface DocPage { slug: string; title: string; description: string; group: string; order: number; html: string; toc: { id: string; text: string }[] }

const slugify = (s: string) => s.toLowerCase().replace(/<[^>]+>/g, '').replace(/&[a-z]+;/g, '').replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
const escape = (s: string) => s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

function toolsHtml() {
  const names: Record<string, string> = { browser: 'Browser', simulator: 'Simulator', qa: 'QA', design: 'Design', terminal: 'Terminal', vibex: 'Workspace' };
  const groups = new Map<string, typeof tools>();
  for (const tool of tools) {
    const g = tool.name.split('_')[0];
    groups.set(g, [...(groups.get(g) ?? []), tool]);
  }
  return [...groups].map(([g, list]) =>
    `<h2>${names[g] ?? g} <small style="color:var(--text-faint);font-weight:400">${list.length}</small></h2>` +
    list.map((tool) => `<div class="tool-ref" id="${tool.name}"><code>${tool.name}</code><p>${escape(tool.description)}</p></div>`).join(''),
  ).join('');
}

function parse(path: string, raw: string): DocPage {
  const match = raw.match(/^---\n([\s\S]*?)\n---\n?/);
  const meta: Record<string, string> = {};
  for (const line of (match?.[1] ?? '').split('\n')) {
    const i = line.indexOf(':');
    if (i > 0) meta[line.slice(0, i).trim()] = line.slice(i + 1).trim();
  }
  const body = match ? raw.slice(match[0].length) : raw;
  let html = marked.parse(body, { async: false }) as string;
  if (meta.tools === 'true') html += toolsHtml();
  const toc: DocPage['toc'] = [];
  html = html.replace(/<h2>([\s\S]*?)<\/h2>/g, (_, inner: string) => {
    const id = slugify(inner.replace(/<small[\s\S]*<\/small>/, ''));
    toc.push({ id, text: inner.replace(/<[^>]+>/g, '').replace(/\s*\d+$/, '') });
    return `<h2 id="${id}">${inner}</h2>`;
  });
  html = html.replace(/<h2 id="([^"]+)">([^<]*)(<small[^>]*>[^<]*<\/small>)<\/h2>/g, '<h2 id="$1">$2$3</h2>');
  const name = path.split('/').pop()!.replace(/\.md$/, '');
  return { slug: name === 'index' ? '' : name, title: meta.title ?? name, description: meta.description ?? '', group: meta.group ?? 'Reference', order: Number(meta.order ?? 99), html, toc };
}

export const pages: DocPage[] = Object.entries(files)
  .map(([p, raw]) => parse(p, raw))
  .sort((a, b) => (GROUPS.indexOf(a.group) - GROUPS.indexOf(b.group)) || (a.slug === '' ? -1 : b.slug === '' ? 1 : a.order - b.order));

export const docPath = (p: DocPage) => (p.slug ? `/docs/${p.slug}/` : '/docs/');

export function Docs({ page, t }: { page: DocPage; t: T }) {
  const i = pages.indexOf(page);
  const prev = pages[i - 1];
  const next = pages[i + 1];
  return (
    <main id="main" className="wrap docs">
      <div>
        <button type="button" className="icon-btn-pill docs-nav-toggle" data-docs-toggle><Menu />{page.group}</button>
        <nav className="docs-side" aria-label="Docs">
          {GROUPS.map((g) => (
            <div key={g}>
              <h5>{g}</h5>
              {pages.filter((p) => p.group === g).map((p) => (
                <a key={p.slug} href={docPath(p)} aria-current={p === page ? 'page' : undefined}>{p.title}</a>
              ))}
            </div>
          ))}
        </nav>
      </div>
      <article className="docs-main">
        <span className="crumb">{page.group}</span>
        <h1>{page.title}</h1>
        {page.description && <p className="lede">{page.description}</p>}
        {page.slug === '' && (
          <div className="docs-hero-cards">
            {pages.filter((p) => ['install', 'get-started', 'the-loop', 'mcp-tools'].includes(p.slug)).map((p) => (
              <a key={p.slug} href={docPath(p)} data-tilt="3"><b>{p.title}</b><span>{p.description}</span></a>
            ))}
          </div>
        )}
        <div className="prose" data-copy-label={t.plain('ui.copy')} data-copied-label={t.plain('ui.copied')} dangerouslySetInnerHTML={{ __html: page.html }} />
        <div className="pager">
          {prev && <a href={docPath(prev)}><small>← Previous</small>{prev.title}</a>}
          {next && <a className="next" href={docPath(next)}><small>Next →</small>{next.title}</a>}
        </div>
      </article>
      <aside className="docs-toc">
        {page.toc.length > 1 && (<><h5>On this page</h5>{page.toc.map((h) => <a key={h.id} href={`#${h.id}`}>{h.text}</a>)}</>)}
      </aside>
    </main>
  );
}
