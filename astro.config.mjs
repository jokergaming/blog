import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://jokergaming.github.io',
  base: '/blog/',
  trailingSlash: 'always',
  markdown: { shikiConfig: { theme: 'github-dark' } },
});
