import { test, expect, vi, beforeEach, afterEach } from 'vitest';
import { useRealtimeSync, SYNCED_TABLES } from '@/hooks/useRealtimeSync';

const cleanups: Array<() => void> = [];
let sharedRef: { current: string | null } = { current: null };
vi.mock('react', () => ({
  useEffect: (fn: () => (() => void) | void) => {
    const cleanup = fn();
    if (typeof cleanup === 'function') cleanups.push(cleanup);
  },
  useRef: () => sharedRef,
}));

const invalidateQueries = vi.fn();
const removeQueries = vi.fn();
vi.mock('@tanstack/react-query', () => ({
  useQueryClient: () => ({ invalidateQueries, removeQueries }),
}));

let authUser: any = { id: 'u1' };
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: authUser }) }));

vi.mock('@/hooks/queryKeys', () => ({
  queryKeys: {
    profile: (u: string) => ['profile', u],
    notifications: (u: string) => ['notifications', u],
    userSettings: (u: string) => ['userSettings', u],
    contacts: () => ['contacts'],
    contactsDays: () => ['contactsDays'],
    contactsNotes: () => ['contactsNotes'],
    allotment: () => ['allotment'],
    referrerRating: () => ['referrerRating'],
  },
}));

const channelInstances: any[] = [];
const subscribeCallbacks: Array<{ name: string; cb: any }> = [];
vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    channel: vi.fn((name: string) => {
      const ch: any = {
        name,
        on: vi.fn(() => ch),
        subscribe: vi.fn((cb: any) => { subscribeCallbacks.push({ name, cb }); return ch; }),
      };
      channelInstances.push(ch);
      return ch;
    }),
    removeChannel: vi.fn(),
  },
}));

import { supabase } from '@/integrations/supabase/client';

beforeEach(() => {
  vi.useFakeTimers();
  cleanups.length = 0;
  sharedRef.current = null
  channelInstances.length = 0;
  subscribeCallbacks.length = 0;
  invalidateQueries.mockClear();
  removeQueries.mockClear();
  authUser = { id: 'u1' };
  (supabase.channel as any).mockClear();
  (supabase.removeChannel as any).mockClear();
});

afterEach(() => vi.useRealTimers());

test('Sign out: removes user-scoped cache, creates no channels', () => {
  authUser = { id: 'u1' };
  useRealtimeSync();
  cleanups.splice(0).forEach((c) => c());
  const callsBefore = (supabase.channel as any).mock.calls.length;
  authUser = null;
  useRealtimeSync();
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['notifications', 'u1'] });
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['userSettings', 'u1'] });
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['profile', 'u1'] });
  expect((supabase.channel as any).mock.calls.length).toBe(callsBefore);
});

test('User switch: clears previous user scoped cache', () => {
  authUser = { id: 'u1' };
  useRealtimeSync();
  cleanups.splice(0).forEach((c) => c());
  authUser = { id: 'u2' };
  useRealtimeSync();
  expect(removeQueries).toHaveBeenCalledTimes(3);
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['notifications', 'u1'] });
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['userSettings', 'u1'] });
  expect(removeQueries).toHaveBeenCalledWith({ queryKey: ['profile', 'u1'] });
});

test('Subscribes to a channel per table with user filter where configured', () => {
  useRealtimeSync();
  expect(channelInstances).toHaveLength(SYNCED_TABLES.length);
  for (const ch of channelInstances) {
    const [event, opts] = ch.on.mock.calls[0];
    expect(event).toBe('postgres_changes');
    expect(opts.event).toBe('*');
    expect(opts.schema).toBe('public');
    const table = ch.name.split(':')[1];
    const spec = SYNCED_TABLES.find((t) => t.table === table)!;
    expect(opts.table).toBe(table);
    if (spec.filter) expect(opts.filter).toBe('user_id=eq.u1');
    else expect(opts).not.toHaveProperty('filter');
  }
});

test('SUBSCRIBED triggers debounced invalidation of all distinct keys', () => {
  useRealtimeSync();
  subscribeCallbacks.forEach(({ cb }) => cb('SUBSCRIBED'));
  expect(invalidateQueries).not.toHaveBeenCalled();
  vi.advanceTimersByTime(160);
  expect(invalidateQueries).toHaveBeenCalledTimes(7);
});

test('Payload invalidates the table own queryKey after debounce', () => {
  useRealtimeSync();
  const ch = channelInstances.find((c) => c.name.includes('contacts_allotment'));
  const handler = ch.on.mock.calls[0][2];
  handler({ eventType: 'INSERT' });
  handler({ eventType: 'UPDATE' });
  vi.advanceTimersByTime(160);
  expect(invalidateQueries).toHaveBeenCalledTimes(1);
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['allotment'] });
});

test('Burst of events collapses into one invalidation', () => {
  useRealtimeSync();
  const handler = channelInstances[0].on.mock.calls[0][2];
  handler({ eventType: 'INSERT' });
  handler({ eventType: 'UPDATE' });
  handler({ eventType: 'DELETE' });
  vi.advanceTimersByTime(160);
  expect(invalidateQueries).toHaveBeenCalledTimes(1);
});

test('CHANNEL_ERROR logs an error', () => {
  const errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {});
  useRealtimeSync();
  subscribeCallbacks[0].cb('CHANNEL_ERROR', { message: 'test' });
  expect(errorSpy).toHaveBeenCalled();
  errorSpy.mockRestore();
});

test('Cleanup removes channels and drops pending timers', () => {
  useRealtimeSync();
  const handler = channelInstances[0].on.mock.calls[0][2];
  handler({ eventType: 'INSERT' });
  const cleanup = cleanups[0];
  cleanup();
  expect(supabase.removeChannel).toHaveBeenCalledTimes(SYNCED_TABLES.length);
  vi.advanceTimersByTime(500);
  expect(invalidateQueries).not.toHaveBeenCalled();
});