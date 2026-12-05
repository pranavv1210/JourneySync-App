import { StitchPage } from '@/components/StitchPage';
import { appVersion } from '@/data/site-content';

export default function HomePage() {
  return (
    <>
      <span className="sr-only">{appVersion}</span>
      <StitchPage reference="web_homepage_desktop" className="stitch-home-desktop" />
      <StitchPage reference="web_homepage_mobile" className="stitch-home-mobile" />
    </>
  );
}
