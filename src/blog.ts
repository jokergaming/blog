import { getCollection } from 'astro:content';

export const base = import.meta.env.BASE_URL;
export const name = 'Joker 的开发笔记';
export const description = '记录编程实践、命令行工具和日常折腾。';
export const repo = 'https://github.com/jokergaming/blog';
export const postUrl = (id: string) => base + 'posts/' + id + '/';
export const formatDate = (date: Date) => date.toLocaleDateString('sv-SE', {timeZone: 'Asia/Shanghai'});

export async function getPosts() {
  const posts = await getCollection('posts', ({data}) => import.meta.env.DEV || !data.draft);
  return posts.sort((a, b) => b.data.date.valueOf() - a.data.date.valueOf());
}
