'use client';

import { useEffect, useMemo, useRef, useState } from 'react';
import { AnimatePresence, motion, useReducedMotion } from 'framer-motion';
import Link from 'next/link';
import { AppModal } from './AppModal';
import { isSupabaseConfigured, supabase } from '@/lib/supabase';
import { trackBetaEvent } from '@/lib/tracking';

const DEVICE_ID_KEY = 'journeysync_beta_device_id';
const REGISTERED_KEY = 'journeysync_beta_registered';

function readLocal(key: string) {
  try { return window.localStorage.getItem(key); } catch { return null; }
}

function writeLocal(key: string, value: string) {
  try { window.localStorage.setItem(key, value); } catch { /* Storage may be disabled. */ }
}

function AppleMark() {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
      <path d="M17.05 20.28c-.98.95-2.05.8-3.08.35-1.09-.46-2.09-.48-3.24 0-1.44.62-2.2.44-3.06-.35C2.79 15.25 3.5 7.59 9.05 7.31c1.35.07 2.29.74 3.08.8 1.18-.24 2.31-.93 3.57-.84 1.51.12 2.65.72 3.4 1.8-3.12 1.87-2.38 5.98.48 7.13-.57 1.5-1.31 2.99-2.53 4.09zM12.03 7.25c-.15-2.23 1.66-4.07 3.74-4.25.29 2.58-2.34 4.5-3.74 4.25z" />
    </svg>
  );
}

type Status =
  | 'idle'
  | 'submitting'
  | 'success'
  | 'ios_waitlist'
  | 'duplicate_email'
  | 'duplicate_device';

function getDeviceId() {
  if (typeof window === 'undefined') return '';
  const existing = readLocal(DEVICE_ID_KEY);
  if (existing) return existing;

  const next =
    window.crypto?.randomUUID?.() ??
    `${Date.now()}-${Math.random().toString(36).slice(2)}`;
  writeLocal(DEVICE_ID_KEY, next);
  return next;
}

function normalizePlatform(value: string) {
  return value === 'ios' ? 'ios' : 'android';
}

function isMissingPlatformColumn(error: unknown): boolean {
  const err = error as { code?: string; message?: string; details?: string } | null;
  const message = err?.message?.toLowerCase() ?? '';
  const details = err?.details?.toLowerCase() ?? '';
  return (
    (err?.code === 'PGRST204' || err?.code === '42703') &&
    (message.includes('platform') || details.includes('platform'))
  );
}

function needsLegacyPayload(error: unknown): boolean {
  const err = error as { code?: string; message?: string; details?: string } | null;
  const message = err?.message?.toLowerCase() ?? '';
  const details = err?.details?.toLowerCase() ?? '';
  return (
    err?.code === '23502' &&
    (message.includes('name') ||
      message.includes('city') ||
      message.includes('vehicle') ||
      details.includes('name') ||
      details.includes('city') ||
      details.includes('vehicle'))
  );
}

async function insertBetaApplication(payload: Record<string, string>) {
  if (!supabase) return { error: { message: 'Supabase not configured' } };

  const response = await supabase.from('beta_applications').insert(payload);

  if (isMissingPlatformColumn(response.error)) {
    const legacyPayload = { ...payload };
    delete legacyPayload.platform;
    return supabase.from('beta_applications').insert(legacyPayload);
  }

  if (!needsLegacyPayload(response.error)) return response;

  return supabase.from('beta_applications').insert({
    ...payload,
    name: 'Beta rider',
    city: 'Not provided',
    vehicle: 'Not provided',
    platform: normalizePlatform(payload.platform),
  });
}

async function sendWelcomeEmail(email: string, platform: string) {
  if (!supabase) return;

  try {
    const { error } = await supabase.functions.invoke('send-beta-welcome-email', {
      body: { email, platform: normalizePlatform(platform) },
    });

    if (error) {
      trackBetaEvent('beta_welcome_email_failed');
      return;
    }

    trackBetaEvent('beta_welcome_email_sent');
  } catch {
    trackBetaEvent('beta_welcome_email_failed');
  }
}

export function JoinBetaModal({
  isOpen,
  onClose,
}: {
  isOpen: boolean;
  onClose: () => void;
}) {
  const shouldReduceMotion = useReducedMotion();
  const [email, setEmail] = useState('');
  const [platform, setPlatform] = useState('');
  const [error, setError] = useState('');
  const [status, setStatus] = useState<Status>('idle');
  const startedRef = useRef(false);

  useEffect(() => {
    if (!isOpen) return;

    const id = window.setTimeout(() => {
      setStatus('idle');
      setEmail('');
      setPlatform('');
      setError('');
      startedRef.current = false;
      trackBetaEvent('beta_modal_open');
    }, 0);
    return () => window.clearTimeout(id);
  }, [isOpen]);

  const normalizedEmail = useMemo(() => email.trim().toLowerCase(), [email]);
  const isEmailValid = useMemo(
    () => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(normalizedEmail),
    [normalizedEmail],
  );
  const canSubmit = isEmailValid && Boolean(platform) && status !== 'submitting';

  const markStarted = () => {
    if (startedRef.current) return;
    startedRef.current = true;
    trackBetaEvent('beta_form_started');
  };

  const fireSuccessConfetti = async () => {
    if (shouldReduceMotion) return;
    const { default: confetti } = await import('canvas-confetti');
    confetti({
      particleCount: 50,
      spread: 50,
      startVelocity: 25,
      scalar: 0.75,
      origin: { y: 0.5 },
      colors: ['#ea580c', '#f97316', '#ffedd5'],
    });
  };

  const handleSubmit = async (event: React.FormEvent<HTMLFormElement>) => {
    event.preventDefault();

    if (!normalizedEmail) {
      setError('Enter your email address.');
      return;
    }

    if (!isEmailValid) {
      setError('Enter a valid email address.');
      return;
    }

    if (!platform) {
      setError('Choose Android or iOS.');
      return;
    }

    if (readLocal(REGISTERED_KEY) === 'true') {
      setStatus('duplicate_device');
      trackBetaEvent('beta_duplicate_device');
      return;
    }

    if (!isSupabaseConfigured || !supabase) {
      setError('Beta registration is temporarily unavailable. Please try again soon.');
      return;
    }

    setStatus('submitting');
    setError('');
    trackBetaEvent('beta_submit');

    const deviceId = getDeviceId();

    const { error: dbError } = await insertBetaApplication({
      email: normalizedEmail,
      device_id: deviceId,
      platform: normalizePlatform(platform),
    });

    const err = dbError as
      | { code?: string; message?: string; details?: string; status?: number }
      | null
      | undefined;

    if (err) {
      const message = err.message?.toLowerCase() ?? '';
      const details = err.details?.toLowerCase() ?? '';
      const isDuplicate = err.code === '23505' || err.status === 409 || message.includes('duplicate');

      if (isDuplicate) {
        const deviceDuplicate = message.includes('device_id') || details.includes('device_id');
        setStatus(deviceDuplicate ? 'duplicate_device' : 'duplicate_email');
        trackBetaEvent(deviceDuplicate ? 'beta_duplicate_device' : 'beta_duplicate_email');
        return;
      }

      if (err.code === '42P01' || err.code === 'PGRST205') {
        setError('Beta registration table is missing. Please contact support.');
      } else if (err.code === '42501') {
        setError('Beta registration is blocked by permissions.');
      } else {
        setError('Something went wrong. Please try again.');
      }
      setStatus('idle');
      return;
    }

    writeLocal(REGISTERED_KEY, 'true');
    setStatus(platform === 'ios' ? 'ios_waitlist' : 'success');
    trackBetaEvent('beta_success');
    void sendWelcomeEmail(normalizedEmail, platform);
    if (platform === 'android') void fireSuccessConfetti();
  };

  const statusTitle =
    status === 'duplicate_email'
      ? 'Already registered'
      : status === 'duplicate_device'
      ? 'Device already registered'
      : status === 'ios_waitlist'
      ? 'iOS is in development'
      : "You're on the beta";

  const statusMessage =
    status === 'duplicate_email'
      ? platform === 'ios'
        ? 'This email is already registered. JourneySync for iOS is still in development; you can try the Android beta in the meantime.'
        : 'This email is already on the JourneySync beta list. Download the latest signed Android build below.'
      : status === 'duplicate_device'
      ? platform === 'ios'
        ? 'This device is already registered. JourneySync for iOS is still in development; you can try the Android beta in the meantime.'
        : 'This device already joined the beta. Download the latest signed Android build below.'
      : status === 'ios_waitlist'
      ? 'We saved your email for iOS updates. JourneySync for iOS is still in development; you can try the Android beta in the meantime.'
      : 'Registration complete. Download the latest signed Android beta below.';

  const showsResult =
    status === 'success' ||
    status === 'ios_waitlist' ||
    status === 'duplicate_email' ||
    status === 'duplicate_device';

  const resultCta =
    platform === 'ios' || status === 'ios_waitlist'
      ? 'Try the Android beta'
      : 'Download Android beta';

  return (
    <AppModal
      isOpen={isOpen}
      onClose={onClose}
      title="Join the JourneySync beta"
      labelledBy="join-beta-title"
      size="md"
      maxWidth="32rem"
      panelClassName="border-white/12 bg-[linear-gradient(145deg,rgba(34,37,33,0.94),rgba(16,17,15,0.9))] text-[#F4EFEA] backdrop-blur-2xl"
      headerClassName="border-white/10 bg-[#191B18]/72 text-[#F4EFEA]"
    >
      <div className="relative">
        <div className="pointer-events-none absolute -top-10 left-1/2 h-24 w-24 -translate-x-1/2 rounded-full bg-orange-300/40 blur-3xl" />
        <AnimatePresence mode="wait">
          {showsResult && (
            <motion.section
              key={status}
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: 8 }}
              transition={{ duration: 0.2 }}
              className="space-y-5 py-4 text-center"
            >
              <div className="mx-auto grid h-14 w-14 place-items-center rounded-full border border-orange-200 bg-orange-50 text-orange-600">
                <span className="material-symbols-outlined text-2xl">check_circle</span>
              </div>
              <div className="space-y-2">
                <h3 className="text-xl font-extrabold tracking-tight">{statusTitle}</h3>
                <p className="text-sm leading-relaxed text-[#ACABA8]">{statusMessage}</p>
              </div>
              <Link
                href="/beta/download"
                className="inline-flex min-h-11 items-center justify-center rounded-xl bg-[#d46211] px-6 text-sm font-bold text-white transition hover:bg-[#b6520e]"
              >
                {resultCta}
              </Link>
            </motion.section>
          )}

          {!showsResult && (
            <motion.form
              key="form"
              initial={{ opacity: 0, y: 8 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0, y: 8 }}
              transition={{ duration: 0.2 }}
              className="space-y-5"
              onSubmit={handleSubmit}
            >
              <p className="text-sm leading-relaxed text-[#ACABA8]">
                Choose your platform, enter your email, and we will guide you to the latest beta build and updates.
              </p>

              <fieldset className="space-y-3" aria-label="Select platform">
                <legend className="font-label text-sm font-semibold text-[#F4EFEA]">
                  Choose your platform
                </legend>
                <div className="grid grid-cols-2 gap-2">
                  {[
                    {
                      key: 'android',
                      label: 'Android',
                      icon: <span className="material-symbols-outlined text-[19px]">android</span>,
                    },
                    {
                      key: 'ios',
                      label: 'iOS',
                      icon: <AppleMark />,
                    },
                  ].map((item) => (
                    <button
                      key={item.key}
                      type="button"
                      className={`inline-flex min-h-12 items-center justify-center gap-2 rounded-2xl border px-3 font-label text-sm font-semibold transition ${
                        platform === item.key
                          ? 'border-[#FA9129] bg-[#4D2600]/75 text-[#FFDCC3] shadow-[0_0_24px_rgba(217,119,6,0.16)]'
                          : 'border-white/10 bg-white/[0.055] text-[#F4EFEA] hover:border-white/20 hover:bg-white/[0.09]'
                      }`}
                      onClick={() => {
                        setPlatform(item.key);
                        markStarted();
                      }}
                      aria-pressed={platform === item.key}
                    >
                      {item.icon}
                      {item.label}
                    </button>
                  ))}
                </div>
              </fieldset>

              <label className="block space-y-2 text-sm font-medium text-[#F4EFEA]" htmlFor="beta-email">
                Email
                <div className="relative">
                  <span className="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-[#ACABA8] material-symbols-outlined text-base">
                    mail
                  </span>
                  <input
                    id="beta-email"
                    type="email"
                    autoComplete="email"
                    inputMode="email"
                    value={email}
                    onChange={(e) => {
                      setEmail(e.target.value);
                      setError('');
                      markStarted();
                    }}
                    className="w-full rounded-2xl border border-white/12 bg-black/20 py-3.5 pl-10 pr-4 font-body text-sm text-[#F4EFEA] outline-none transition placeholder:text-[#777975] focus:border-[#FA9129] focus:ring-2 focus:ring-[#D97706]/20"
                    placeholder="you@example.com"
                    aria-invalid={Boolean(error)}
                    required
                  />
                </div>
              </label>

              {error && (
                <p className="rounded-xl border border-red-200 bg-red-50 px-3 py-2 text-sm text-red-700" role="alert">
                  {error}
                </p>
              )}

              <button
                type="submit"
                disabled={!canSubmit}
                className="inline-flex min-h-[52px] w-full items-center justify-center gap-2 rounded-2xl bg-[#D97706] px-4 font-label text-sm font-bold text-[#10110F] transition hover:bg-[#FA9129] disabled:cursor-not-allowed disabled:bg-[#704317] disabled:text-[#ACABA8]"
              >
                {status === 'submitting' ? (
                  <>
                    <span className="inline-block h-4 w-4 animate-spin rounded-full border-2 border-white/30 border-t-white" />
                    Submitting...
                  </>
                ) : (
                  <>
                    Join beta
                    <span className="material-symbols-outlined text-base">arrow_forward</span>
                  </>
                )}
              </button>

              <p className="text-center text-xs leading-relaxed text-[#8E908C]">
                By joining beta, you agree to receive JourneySync beta updates and release guidance.
              </p>
            </motion.form>
          )}
        </AnimatePresence>
      </div>
    </AppModal>
  );
}
