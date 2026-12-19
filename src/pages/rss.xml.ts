import rss from '@astrojs/rss';
import { getPosts, name, locale } from '../blog';

export async function feed(site: URL, en = false) {
  const {home, lang, description, postUrl} = locale(en);
  return rss({
    title: name, description, site: new URL(home, site),
    customData: `<language>${lang}</language>`,
    items: (await getPosts(en)).map(({id, post: {data}}) => ({
      title: data.title, description: data.description, pubDate: data.date,
      categories: data.tags, link: new URL(postUrl(id), site).href,
    })),
  });
}

export const GET = ({site}) => feed(site);
