---
title: Do I have to download my npm packages again when I switch to pnpm?
date: 2026-12-20
description: I imported 197 tarballs from npm’s cache into an empty pnpm store, installed offline, and measured the space used by two copies of this blog.
tags: [Node.js, npm, pnpm, Linux]
---

The first time I switched this blog to pnpm, I ran `pnpm import`, started the
install, and watched pnpm **download 196 of the 197 packages**. What happened to
the copies npm had just downloaded?

They were still sitting in npm’s cache. `pnpm import` had read the versions in
`package-lock.json` and written a new `pnpm-lock.yaml`. That left the tarballs
untouched.

I went back to the npm version of the blog and tried again with an empty pnpm
store. This time I fed pnpm the tarballs from npm’s cache before running an
offline install.

```text
Progress: resolved 197, reused 197, downloaded 0, added 197, done
```

## Keep package-lock.json for now

I tested this on Linux with Node.js 26, npm 11 and pnpm 12.30.1. These steps
cover a single-package project. Stop the dev server, open a shell in the project
root and keep the old `node_modules` around as a backup.

Set `"packageManager": "pnpm@12.30.1"` in `package.json`. Add the following line
to `pnpm-workspace.yaml` in the project root, creating the file if needed.

```yaml
virtualStoreType: global
```

That lets pnpm share the links between packages too. Each project keeps links to
its own dependencies.

This blog pins two dependencies of `svgo`. I moved the overrides from
`package.json` into the same YAML file. Skip this example if you don’t use these
overrides.

```yaml
overrides:
  'svgo>css-what': '8.1.0'
  'svgo>css-select': '7.0.0'
```

Generate the lockfile and check where each tool keeps its packages.

```bash
pnpm import
npm config get cache
pnpm store path
```

The import may contact the registry for version information. The part we can
avoid here is fetching the package tarballs again.

## Give pnpm the tarballs npm already has

[Download npm-cache-to-pnpm.mjs](/blog/scripts/npm-cache-to-pnpm.mjs) ·
[Read the source on GitHub](https://github.com/jokergaming/blog/blob/main/public/scripts/npm-cache-to-pnpm.mjs)

Save the script to your Downloads folder and review it. Run it from the root of
a project you trust, adjusting the path as needed.

```bash
node ~/Downloads/npm-cache-to-pnpm.mjs
```

The filenames in npm’s cache look like long strings of letters and numbers. The
`integrity` field in the lockfile tells us which one to open. The script checks
the SHA-512 digest of each tarball it finds, writes a temporary copy with a
`.tgz` extension and hands the directory to `pnpm store add`. It removes the
temporary files and leaves npm’s cache alone.

The script uses npm’s current `_cacache/content-v2` layout and handles SHA-512
entries in v2 and v3 npm lockfiles. If you’ve cleared the cache and only have
the unpacked files in `node_modules`, this method won’t recover the original
tarballs.

Here’s what I got on Linux.

```text
Cached: 197, missing: 95, skipped: 0
Imported 197 tarballs into the pnpm store.
```

How did the install work with 95 packages missing? The lockfile includes builds
for other platforms, including macOS and Windows. My Linux machine could skip
those. An offline install will tell you whether you have everything you need.

## Try an offline install

Make sure the backup name is available first.

```bash
mv node_modules node_modules.npm
pnpm install --offline --frozen-lockfile
```

The first flag keeps pnpm offline. The second keeps the lockfile unchanged. If a
required package is missing, stop here to stay offline. If you’re happy to fetch
the missing packages, rerun the install without `--offline`.

```bash
pnpm run build
readlink -f node_modules/astro
```

Replace `astro` with a direct dependency of your project. On my machine that
link now points into the global pnpm store. Keep the new `node_modules`
directory around so commands like `pnpm dev` can find the packages.

Once the build, tests and dev server work, remove the backup `node_modules.npm`
and the old `package-lock.json`. Commit the new lockfile and configuration along
with `package.json`. On GitHub Actions, set up pnpm before enabling the pnpm
cache and replace `npm ci` with `pnpm install --frozen-lockfile`. Here’s
[the workflow for this blog](https://github.com/jokergaming/blog/blob/main/.github/workflows/pages.yml).

## How much space did that save?

The blog’s local `node_modules` shrank to a few MiB. Most of the files were
still on my machine, so I counted the store too.

I installed two identical copies of the blog on the same Linux temporary
filesystem and ran `du -sch` right after installation. Both pnpm projects shared
a store that started empty. I excluded the source, build output and pre-existing
npm download cache from both totals.

| Two copies of the blog | Directories counted | Total |
| --- | --- | ---: |
| npm | Both `node_modules` directories | 343 MiB |
| pnpm | Both `node_modules` directories and the entire store | 169 MiB |

That saved about **174 MiB**. The projects had identical dependencies, so the
second copy could reuse almost everything. Moving a single project to a fresh
store won’t save nearly as much.

Next time I clone the blog into another directory, I can skip the script. As
long as the packages are still in the store, this is all I need.

```bash
pnpm install --offline --frozen-lockfile
```
