import type { MetadataRoute } from 'next';
import { stitchRoutes } from '@/lib/stitch-pages';

export default function sitemap(): MetadataRoute.Sitemap {
  const excluded = ['/403', '/404', '/500', '/maintenance', '/offline', '/about', '/contact', '/download', '/faq', '/features', '/how-it-works', '/safety'];
  return ['/', '/careers', ...Object.keys(stitchRoutes).filter((route) => !excluded.includes(route))].map((route) => ({
    url: new URL(route, 'https://journeysyncrideapp.in').toString(),
    changeFrequency: route === '/' ? 'weekly' : 'monthly',
    priority: route === '/' ? 1 : 0.7,
  }));
}
