# jokergaming’s blog

[博客首页](https://jokergaming.github.io/blog/) · [归档](https://jokergaming.github.io/blog/archive/) · [RSS](https://jokergaming.github.io/blog/rss.xml) · [发布记录](https://github.com/jokergaming/blog/actions/workflows/pages.yml)

## 主题和语言

点击导航栏最右侧的图标，依次切换矩阵、湖畔晨光和湖畔夜色。用键盘聚焦按钮后，按 Enter 或空格切换。首次访问默认使用矩阵，浏览器会记住你的选择。系统开启减少动态效果后，主题会即时切换，字符雨也会静止。

点 EN 或中文可在当前页面切换语言。中文首页沿用 `/blog/`，英文首页为 `/blog/en/`。要为文章增加英文版，在 `src/content/posts/en/` 下创建同名 Markdown 文件，翻译标题、摘要和正文，保留原日期。没有译文时，英文页面会标注并展示中文原文。

## 在线写文章

[新建 Markdown 文章](https://github.com/jokergaming/blog/new/main/src/content/posts) 时用英文小写字母和连字符命名，例如 `terminal-notes.md`。复制下面的模板，改好标题和日期，点 Preview 检查正文和表格，提交到 `main` 后自动发布。每篇文章底部都有「在 GitHub 上编辑」链接。

```markdown
---
title: 终端使用笔记
date: 2026-12-19
description: 用一句话介绍文章，会显示在首页和 RSS 中。
tags: [CLI, Linux]
draft: false
---

这里写正文。页面会自动显示文章标题。

## 第一个小节

二级和三级标题会生成目录。
```

图片放在 `public/images/` 下，正文用 `![图片说明](/blog/images/demo.png)`。在上面的元数据里加 `cover: images/demo.png` 可设置首页缩略图。

## 本地预览和发布

建议用 Node.js 24 LTS 最新补丁版或 26，pnpm 版本由 `package.json` 的 `packageManager` 指定。第一次进入仓库或依赖更新后运行 `pnpm install --frozen-lockfile`。

```sh
pnpm run new terminal-notes "终端使用笔记"
pnpm run dev
```

打开 [本地预览](http://localhost:4321/blog/)，编辑 `src/content/posts/terminal-notes.md`，保存后页面会自动更新。新文章默认带有 `draft: true`，仅在开发预览时展示。**公开仓库里的草稿源码仍然可见。** 私人草稿请留在本地。

发布前把 `draft` 改成 `false`，确认日期并检查构建。日期用于排序，不会定时发布。

```sh
pnpm run build
git add src/content/posts/terminal-notes.md
git commit -m "发布终端使用笔记"
git push origin main
```

GitHub Pages 的 Source 选 GitHub Actions。工作流只上传 Astro 生成的 `dist/`。站点路径在 `astro.config.mjs` 中设置，博客名称和简介在 `src/blog.ts` 中。
