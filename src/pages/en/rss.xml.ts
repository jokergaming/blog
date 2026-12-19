import { feed } from '../rss.xml';
export const GET = ({site}) => feed(site, true);
