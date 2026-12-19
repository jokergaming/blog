import rss from '@astrojs/rss';
import { getPosts, name, description, postUrl, base } from '../blog';

export async function GET({ site }) {
  return rss({
    title: name, description, site: new URL(base, site),
    customData: '<language>zh-CN</language>',
    items: (await getPosts()).map(({id, data}) => ({
      title: data.title, description: data.description, pubDate: data.date,
      categories: data.tags, link: new URL(postUrl(id), site).href,
    })),
  });
}
