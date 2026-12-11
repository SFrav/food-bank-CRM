import { test, expect, vi, beforeEach } from 'vitest';
import { useCalendar } from '@/hooks/useCalendar';

const stateSetters: any[] = [];
const effects: Array<() => void> = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn((fn) => { effects.push(fn); }),
}));

const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() }));
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: null, error: null });
});

import { supabase } from '@/integrations/supabase/client';

const event = {
  id: 'evt-1',
  subject: 'Note',
  scheduled_at: '2027-01-01T00:00:00Z',
  location: 'Loc',
  entry_type: 'event',
  status: 'scheduled',
  notes: 'n',
  created_at: '2027-01-01T00:00:00Z',
};

test('Fetch Events: success maps data and clears loading', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [event], error: null });
  const { fetchEvents } = useCalendar();
  await fetchEvents(new Date('2024-01-15'));
  expect(supabase.rpc).toHaveBeenCalledWith('get_calendar', {
    start_date: expect.any(String),
    end_date: expect.any(String),
  });
  expect(stateSetters[0]).toHaveBeenCalledWith([expect.objectContaining({ id: 'evt-1', subject: 'Note', starts_at: event.scheduled_at, status: 'scheduled' })]);
  expect(stateSetters[1]).toHaveBeenCalledWith(true);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Fetch Events: failure sets error and toasts', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetchEvents } = useCalendar();
  await fetchEvents();
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Fetch failed' }));
});

test('Fetch Events: does nothing when user is missing', async () => {
  mockUser = null;
  const { fetchEvents } = useCalendar();
  await fetchEvents();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Delete Event: success removes entry, toasts and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_calendar') return Promise.resolve({ data: null, error: null });
    if (fn === 'get_calendar') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteEvent } = useCalendar();
  const res = await deleteEvent('evt-1');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('delete_calendar', { p_id: 'evt-1' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ title: 'Deleted' }));
  expect(supabase.rpc).toHaveBeenCalledWith('get_calendar', expect.any(Object));
});

test('Delete Event: failure toasts and returns error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteEvent } = useCalendar();
  const res = await deleteEvent('evt-1');
  expect(res.success).toBe(false);
  expect(res.error).toBe('Delete failed');
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Delete failed' }));
});

test('Delete Event: violation message mapped', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'uq_contacts_email', code: '23505' } });
  const { deleteEvent } = useCalendar();
  const res = await deleteEvent('evt-1');
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'A contact with this email address already exists' }));
});

test('Delete Event: without user does not call RPC', async () => {
  mockUser = null;
  const { deleteEvent } = useCalendar();
  await deleteEvent('evt-1');
  expect(supabase.rpc).not.toHaveBeenCalled();
});