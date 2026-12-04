// Fetches Vibex's GitHub releases into src/content/releases.json for the changelog page. Runs before
// every build; when GitHub can't be reached, the copy from the last build stays and the build goes on.
import { writeFileSync, existsSync } from 'node:fs';
import { dirname, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const file = resolve(dirname(fileURLToPath(import.meta.url)), '../src/content/releases.json');
try {
  const headers = { Accept: 'application/vnd.github+json', 'User-Agent': 'vibex-site-build' };
  if (process.env.GITHUB_TOKEN) headers.Authorization = `Bearer ${process.env.GITHUB_TOKEN}`;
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
    }));
  writeFileSync(file, JSON.stringify(releases, null, 1) + '\n');
  console.log(`Changelog: ${releases.length} releases, latest ${releases[0]?.tag}`);
} catch (error) {
  if (!existsSync(file)) writeFileSync(file, '[]\n');
  console.warn(`Changelog: kept the last copy (${error.message})`);
}
