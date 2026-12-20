import { NextResponse } from 'next/server';

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function POST(request: Request) {
  const origin = request.headers.get('origin');
  if (origin && origin !== new URL(request.url).origin) {
    return NextResponse.json({ message: 'Request origin is not allowed.' }, { status: 403 });
  }
  if (!request.headers.get('content-type')?.toLowerCase().startsWith('application/json')) {
    return NextResponse.json({ message: 'Expected JSON.' }, { status: 415 });
  }
  if (Number(request.headers.get('content-length')) > 12_000) {
    return NextResponse.json({ message: 'Message is too long.' }, { status: 413 });
  }
  const data = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const name = typeof data?.name === 'string' ? data.name.trim() : '';
  const email = typeof data?.email === 'string' ? data.email.trim() : '';
  const topic = typeof data?.topic === 'string' ? data.topic.trim() : '';
  const message = typeof data?.message === 'string' ? data.message.trim() : '';
  if (!name || name.length > 120 || email.length > 254 || !emailPattern.test(email) ||
      topic.length > 100 || !message || message.length > 2_000) {
    return NextResponse.json({ message: 'Enter your name, a valid email address, and a message.' }, { status: 400 });
  }
  const endpoint = process.env.CONTACT_WEBHOOK_URL;
  if (!endpoint) {
    return NextResponse.json({ message: 'Message delivery is currently unavailable. Please try again later.' }, { status: 503 });
  }
  const response = await fetch(endpoint, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ name, email, topic, message }),
    signal: AbortSignal.timeout(10_000),
  }).catch(() => null);
  if (!response?.ok) {
    return NextResponse.json({ message: 'Message delivery failed. Please try again later.' }, { status: 502 });
  }
  return NextResponse.json({ message: 'Message sent.' });
}
