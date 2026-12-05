import { NextResponse } from 'next/server';

const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

export async function POST(request: Request) {
  const data = (await request.json().catch(() => null)) as Record<string, unknown> | null;
  const name = typeof data?.name === 'string' ? data.name.trim() : '';
  const email = typeof data?.email === 'string' ? data.email.trim() : '';
  const topic = typeof data?.topic === 'string' ? data.topic.trim() : '';
  const message = typeof data?.message === 'string' ? data.message.trim() : '';
  if (!name || !emailPattern.test(email) || !message) {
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
