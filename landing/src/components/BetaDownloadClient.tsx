'use client';

import Link from 'next/link';
import Image from 'next/image';
import { motion, useReducedMotion } from 'framer-motion';
import { apkDownloadPath, appVersion } from '@/data/site-content';

export function BetaDownloadClient() {
  const reduceMotion = useReducedMotion();

  return (
    <main className="beta-download-page">
      <section className="beta-download-shell">
        <motion.div
          initial={reduceMotion ? false : { opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.55 }}
          className="beta-download-card"
        >
          <Link href="/" className="beta-download-brand">
            <Image src="/logo.png" alt="JourneySync logo" width={32} height={32} />
            JourneySync
          </Link>

          <h1>Download JourneySync Beta</h1>
          <p>
            Install the latest Android beta build. If this opened inside Gmail,
            use Chrome for the smoothest download.
          </p>

          <div className="beta-download-panel">
            <span className="material-icons-round">android</span>
            <div>
              <strong>Android beta</strong>
              <small>{appVersion} - APK download</small>
            </div>
          </div>

          <a href={apkDownloadPath} download className="beta-download-primary">
            <span className="material-icons-round">download</span>
            Download APK
          </a>

          <p className="beta-download-note">
            Installation problem? Delete any older downloaded APK and download again in Chrome. If
            you previously installed a development build, uninstall it before installing this signed
            beta because Android cannot update across different signing certificates.
          </p>

          <p className="beta-download-note">
            iOS TestFlight is not public yet. For iOS access, email{' '}
            <a href="mailto:journeysync.app@gmail.com?subject=JourneySync%20iOS%20TestFlight%20access">
              journeysync.app@gmail.com
            </a>
            .
          </p>
        </motion.div>
      </section>
    </main>
  );
}
