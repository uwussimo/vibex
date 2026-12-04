import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// The site builds into ../docs, which Cloudflare Pages serves as it is. scripts/prerender.mjs then
// writes every language and docs page as static HTML; React only mounts the effects in the browser.
export default defineConfig({
  plugins: [react()],
  build: { outDir: '../docs', emptyOutDir: true, assetsDir: 'assets' },
  ssr: { noExternal: true },
});
