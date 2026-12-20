---
title: 从 npm 换到 pnpm，下载过的包还要再下一遍吗？
date: 2026-12-20
description: 把 npm 缓存里的 197 个包直接导进 pnpm 的全局存储，断网也能装。再装一份同样的博客，算算两份项目一共省了多少空间。
tags: [Node.js, npm, pnpm, Linux]
---

这个博客第一次换到 pnpm 时，我跑了 `pnpm import`，接着装依赖。
看了一眼进度，197 个包，**又下了 196 个**。

明明 npm 刚装过，怎么还要下？

`pnpm import` 读的是 `package-lock.json`，帮我把依赖版本写进 `pnpm-lock.yaml`。
至于 npm 下载的压缩包，还好好地躺在 npm 自己的缓存里。

我拿迁移前的博客又试了一遍。
这次让 pnpm 用一个空的全局存储目录（store）。
我先把 npm 缓存里的包导进去，再让 pnpm 离线安装。

```text
Progress: resolved 197, reused 197, downloaded 0, added 197, done
```

这回 197 个包全用上了。

## 先别删 package-lock.json

我用的是 Linux、Node.js 26、npm 11 和 pnpm 12.30.1。
下面按一个普通的单包项目来操作，在项目根目录里跑命令。
先停掉开发服务器，留着原来的 `node_modules`，万一没装好还能换回来。

在 `package.json` 里加上 `"packageManager": "pnpm@12.30.1"`，有这个字段就改掉原来的值。
然后在项目根目录的 `pnpm-workspace.yaml` 里加一行。
没有这个文件就新建一个。

```yaml
virtualStoreType: global
```

这样连包和包之间的链接也由 pnpm 集中管理，项目里只要留着指向它们的入口。

这个博客还给 `svgo` 的两个依赖指定了版本。
我把原来 `package.json` 里的 `overrides` 移到了同一个 YAML 文件里。
你的项目没这两条就跳过。

```yaml
overrides:
  'svgo>css-what': '8.1.0'
  'svgo>css-select': '7.0.0'
```

现在生成锁文件，顺手看看两边各把东西放在哪儿。

```bash
pnpm import
npm config get cache
pnpm store path
```

这一步可能联网查版本信息。后面能省掉的是重复下载依赖包的流量。

## 把 npm 下过的包交给 pnpm

[下载 npm-cache-to-pnpm.mjs](/blog/scripts/npm-cache-to-pnpm.mjs) ·
[在 GitHub 看源码](https://github.com/jokergaming/blog/blob/main/public/scripts/npm-cache-to-pnpm.mjs)

把脚本存到下载目录，先看看源码，再回到你信任的项目里跑。
文件放在别处就把路径改一下。

```bash
node ~/Downloads/npm-cache-to-pnpm.mjs
```

npm 缓存里的文件名是一长串字符。
好在 `package-lock.json` 里每个包的 `integrity` 字段就能帮我们找到对应的文件。
脚本找到原始压缩包，核对 SHA-512，再把它们复制到临时目录，加上 `.tgz` 后缀。
接下来，一条 `pnpm store add` 命令就能把整个目录里的包导入 store。
用完就删临时目录，npm 的缓存留在原处。

脚本读的是 npm 目前的 `_cacache/content-v2` 目录。
它支持第 2、3 版锁文件里带 SHA-512 的包。
只有解压后的 `node_modules`，原来的下载缓存已经清了，这个办法就用不上了。

我这边找到了 197 个包。

```text
Cached: 197, missing: 95, skipped: 0
Imported 197 tarballs into the pnpm store.
```

少了 95 个，怎么还能离线装？
翻了下锁文件，里面连给 macOS 和 Windows 准备的包都有。
我这台 Linux 电脑用不着它们。
到底缺不缺，直接试就知道了。

## 让 pnpm 离线装一次

确认没有同名备份目录后再执行。

```bash
mv node_modules node_modules.npm
pnpm install --offline --frozen-lockfile
```

`--offline` 让 pnpm 只用本地已有的包，`--frozen-lockfile` 让它照着锁文件装。
要是报缺包，想保持离线就先停在这里。
允许联网的话，去掉 `--offline` 再跑一次，pnpm 会补齐缺的包。

```bash
pnpm run build
readlink -f node_modules/astro
```

把 `astro` 换成你项目里的一个直接依赖。
我这里看到的路径已经指向 pnpm 的全局存储了。
以后照常跑 `pnpm dev`，项目里的 `node_modules` 还得留着。

等构建、测试和本地预览都正常，再删掉备份 `node_modules.npm` 和旧的 `package-lock.json`。
把新的锁文件、配置和 `package.json` 一起提交。
用 GitHub Actions 的话，先装 pnpm，再把缓存改成 `pnpm`。
把 `npm ci` 换成 `pnpm install --frozen-lockfile`。
可以直接看[这个博客的发布配置](https://github.com/jokergaming/blog/blob/main/.github/workflows/pages.yml)。

## 省了多少空间？

只看博客目录，`node_modules` 从一百多 MiB 缩到了几 MiB。
可那些包还在电脑上呢，算账得把 store 也带上。

我在同一个 Linux 临时文件系统（tmpfs）里放了两份一模一样的博客。
刚装完依赖就用 `du -sch` 算合计。
pnpm 用单独的空 store 起步，两份博客共用它。
两边都没算源码、构建产物和原来就有的 npm 下载缓存。

| 两份博客 | 计入的目录 | 合计 |
| --- | --- | ---: |
| npm | 两个项目的 `node_modules` | 343 MiB |
| pnpm | 两个项目的 `node_modules` 加上整个 store | 169 MiB |

这次省了约 **174 MiB**。
两份博客的依赖完全一样，第二份几乎全能复用。
要是电脑上只有这一个项目，光把包挪个地方，省不了这么多。

下次再把这个博客克隆到另一个目录，只要 store 里的包还在，进目录跑一条命令就够了。
上面的脚本只在从 npm 搬过来时用一次。

```bash
pnpm install --offline --frozen-lockfile
```
