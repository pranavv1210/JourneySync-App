import { readStitchReference } from '@/lib/stitch-pages';
import { StitchInteractions } from '@/components/StitchInteractions';
import { StitchBetaBridge } from '@/components/StitchBetaBridge';

export function StitchPage({
  reference,
  className = '',
  interactive = true,
}: {
  reference: string;
  className?: string;
  interactive?: boolean;
}) {
  const page = readStitchReference(reference);
  return (
    <div className={`stitch-page ${page.bodyClass} ${className}`}>
      <div dangerouslySetInnerHTML={{ __html: page.body }} />
      {interactive && <StitchInteractions />}
      {interactive && <StitchBetaBridge />}
    </div>
  );
}
