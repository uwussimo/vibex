// Writes every page of the site as static HTML into ../docs, from the client build's index.html
// and the server build's render().
import { readFileSync, writeFileSync, mkdirSync, rmSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const here = dirname(fileURLToPath(import.meta.url));
const out = resolve(here, '../../docs');
const ssr = resolve(here, '../.ssr');
const { routes, render } = await import(pathToFileURL(join(ssr, 'entry-server.js')).href);
const template = readFileSync(join(out, 'index.html'), 'utf8');

for (const route of routes) {
  const page = render(route);
  const html = template
    .replace('<!--lang-->', page.lang)
    .replace('<!--head-->', page.head)
    .replace('<!--app-->', page.html);
  const file = join(out, route, 'index.html');
  mkdirSync(dirname(file), { recursive: true });
  writeFileSync(file, html);
}
rmSync(ssr, { recursive: true, force: true });
console.log(`Prerendered ${routes.length} pages into docs/`);
