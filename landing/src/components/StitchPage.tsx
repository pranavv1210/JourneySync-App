import { readStitchReference } from '@/lib/stitch-pages';
import { StitchInteractions } from '@/components/StitchInteractions';
import { StitchBetaBridge } from '@/components/StitchBetaBridge';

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
      <StitchBetaBridge />
    </div>
  );
}
