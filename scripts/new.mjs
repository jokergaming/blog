import { writeFile } from 'node:fs/promises';

const [, , slug, title] = process.argv;
if (!/^[a-z0-9]+(-[a-z0-9]+)*$/.test(slug ?? '') || !title?.trim()) {
  console.error('用法：npm run new -- my-first-post "我的第一篇文章"');
  process.exit(1);
}

const date = new Date().toLocaleDateString('sv-SE', {timeZone: 'Asia/Shanghai'});
const file = `src/content/posts/${slug}.md`;
try {
  await writeFile(file, `---
title: ${JSON.stringify(title)}
date: ${date}
description: ""
tags: []
draft: true
---

在这里写正文。

## 第一个小节
`, {flag: 'wx'});
  console.log(`已创建 ${file}。运行 npm run dev 预览，发布前请把 draft 改为 false。`);
} catch (error) {
  if (error.code !== 'EEXIST') throw error;
  console.error(`${file} 已存在，请换一个文件名。`);
  process.exitCode = 1;
}
