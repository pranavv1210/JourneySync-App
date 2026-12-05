import { readStitchReference } from '@/lib/stitch-pages';
import { StitchInteractions } from '@/components/StitchInteractions';

export function StitchPage({
  reference,
  className = '',
}: {
  reference: string;
  className?: string;
}) {
  const page = readStitchReference(reference);
  return (
    <div className={`stitch-page ${page.bodyClass} ${className}`}>
      <div dangerouslySetInnerHTML={{ __html: page.body }} />
      <StitchInteractions />
    </div>
  );
}
