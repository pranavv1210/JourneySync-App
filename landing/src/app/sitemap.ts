import type { MetadataRoute } from 'next';
import { stitchRoutes } from '@/lib/stitch-pages';

export default function sitemap(): MetadataRoute.Sitemap {
  return ['/', ...Object.keys(stitchRoutes).filter((route) => !['/403', '/404', '/500', '/maintenance', '/offline'].includes(route))].map((route) => ({
    url: new URL(route, 'https://journeysyncrideapp.in').toString(),
    changeFrequency: route === '/' ? 'weekly' : 'monthly',
    priority: route === '/' ? 1 : 0.7,
  }));
}
