import { getCollection } from 'astro:content';

export const base = import.meta.env.BASE_URL;
export const name = 'jokergaming’s blog';
export const repo = 'https://github.com/jokergaming/blog';
export const formatDate = (date: Date) => date.toLocaleDateString('sv-SE', {timeZone: 'Asia/Shanghai'});

export function locale(en = false) {
  const home = en ? base + 'en/' : base;
  return {
    home,
    lang: en ? 'en' : 'zh-CN',
    description: en ? 'Code, command lines and tinkering.' : '记录编程实践、命令行工具和日常折腾。',
    postUrl: (id: string) => home + 'posts/' + id + '/',
  };
}

export async function getPosts(en = false) {
  const entries = await getCollection('posts', ({data}) => import.meta.env.DEV || !data.draft);
  const translations = new Map(entries.filter(p => p.id.startsWith('en/')).map(p => [p.id.slice(3), p]));
  return entries.filter(p => !p.id.startsWith('en/'))
    .sort((a,b) => b.data.date.valueOf() - a.data.date.valueOf())
    .map(post => ({
      id: post.id,
      post: en ? translations.get(post.id) ?? post : post,
      translated: translations.has(post.id),
    }));
}

export async function postPaths(en = false) {
  return (await getPosts(en)).map(({id, post, translated}) => ({
    params: {id}, props: {post, translated, en},
  }));
}
