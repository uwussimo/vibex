// Fetches Vibex's GitHub releases into src/content/releases.json for the changelog page, and the
// people who contributed into src/content/contributors.json. Runs before every build; when GitHub
// can't be reached, the copies from the last build stay and the build goes on.
import { writeFileSync, existsSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const content = resolve(dirname(fileURLToPath(import.meta.url)), '../src/content');
const file = resolve(content, 'releases.json');
const contributorsFile = resolve(content, 'contributors.json');
const headers = { Accept: 'application/vnd.github+json', 'User-Agent': 'vibex-site-build' };
if (process.env.GITHUB_TOKEN) headers.Authorization = `Bearer ${process.env.GITHUB_TOKEN}`;

let contributors = [];
try {
  const response = await fetch('https://api.github.com/repos/uwussimo/vibex/contributors?per_page=100', { headers });
  if (!response.ok) throw new Error(`GitHub answered ${response.status}`);
  contributors = (await response.json())
    .filter((c) => c.type === 'User')
    .map((c) => ({ login: c.login, avatar: c.avatar_url, url: c.html_url, commits: c.contributions }));
  writeFileSync(contributorsFile, JSON.stringify(contributors, null, 1) + '\n');
  console.log(`Contributors: ${contributors.length}`);
} catch (error) {
  if (!existsSync(contributorsFile)) writeFileSync(contributorsFile, '[]\n');
  console.warn(`Contributors: kept the last copy (${error.message})`);
}

/** The people a release's notes @mention, as GitHub lists them under a release. Code spans don't count. */
export function mentions(body) {
  const prose = body.replace(/```[\s\S]*?```/g, '').replace(/`[^`\n]*`/g, '');
  const logins = [...prose.matchAll(/(?:^|[^\w@/])@([A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38})(?![\w-])/g)].map((m) => m[1]);
  return [...new Map(logins.map((l) => [l.toLowerCase(), l])).values()].map((login) => {
    const known = contributors.find((c) => c.login.toLowerCase() === login.toLowerCase());
    return known
      ? { login: known.login, avatar: known.avatar, url: known.url }
      : { login, avatar: `https://avatars.githubusercontent.com/${login}`, url: `https://github.com/${login}` };
  });
}

try {
  const response = await fetch('https://api.github.com/repos/uwussimo/vibex/releases?per_page=100', { headers });
  if (!response.ok) throw new Error(`GitHub answered ${response.status}`);
  const releases = (await response.json())
    .filter((r) => !r.draft && !r.prerelease)
    .map((r) => ({
      tag: r.tag_name,
      name: r.name || r.tag_name,
      date: r.published_at,
      url: r.html_url,
      body: r.body ?? '',
      dmg: r.assets.find((a) => a.name.endsWith('.dmg'))?.browser_download_url ?? null,
      contributors: mentions(r.body ?? ''),
    }));
  writeFileSync(file, JSON.stringify(releases, null, 1) + '\n');
  console.log(`Changelog: ${releases.length} releases, latest ${releases[0]?.tag}`);
} catch (error) {
  if (!existsSync(file)) writeFileSync(file, '[]\n');
  console.warn(`Changelog: kept the last copy (${error.message})`);
}
