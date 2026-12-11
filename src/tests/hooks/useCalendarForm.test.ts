import { test, expect, vi, beforeEach } from 'vitest';
import { useCalendarForm } from '@/hooks/useCalendarForm';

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

const initialCalendar = {
  id: 'cal-1',
  entry_type: 'event' as const,
  subject: 'Existing',
  location: 'Loc',
  beneficiary_id: 'b1',
  scheduled_at: '2027-01-01T10:00:00Z',
  status: 'scheduled' as const,
  notes: 'note',
  created_at: '2027-01-01T00:00:00Z',
};

test('Create Event: success calls onSuccess and toasts nothing', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: 'new-1', error: null });
  const onSuccess = vi.fn();
  const { createEvent } = useCalendarForm({ onSuccess });
  const res = await createEvent();
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('create_calendar', expect.objectContaining({
    p_entry_type: 'referrer_request',
    p_created_by: 'user1',
    p_scheduled_at: expect.any(String),
  }));
  expect(onSuccess).toHaveBeenCalled();
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});

test('Create Event: validates required fields', async () => {
  const onSuccess = vi.fn();
  const { createEvent } = useCalendarForm({ initialCalendar: { ...initialCalendar, entry_type: '' as any }, onSuccess });
  await createEvent();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Please fill in the required details.' }));
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Create Event: failure toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Create failed' } });
  const onSuccess = vi.fn();
  const { createEvent } = useCalendarForm({ onSuccess });
  const res = await createEvent();
  expect(res.success).toBe(false);
  expect(onSuccess).not.toHaveBeenCalled();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Create failed' }));
});

test('Create Event: violation message mapped', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'uq_contacts_phone', code: '23505' } });
  const onSuccess = vi.fn();
  const { createEvent } = useCalendarForm({ onSuccess });
  const res = await createEvent();
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'A contact with this phone number already exists' }));
});

test('Create Event Bulk: success toasts and refreshes', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: null });
  const onSuccess = vi.fn();
  const { createEventBulk } = useCalendarForm({ onSuccess });
  const res = await createEventBulk([{ p_entry_type: 'event', p_scheduled_at: '2024-01-01T00:00:00Z', p_status: 'scheduled', p_created_by: 'user1' }]);
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('create_calendar_bulk', { events: expect.any(Array) });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ title: 'Success' }));
  expect(onSuccess).toHaveBeenCalled();
});

test('Create Event Bulk: failure toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Bulk failed' } });
  const onSuccess = vi.fn();
  const { createEventBulk } = useCalendarForm({ onSuccess });
  const res = await createEventBulk([{ p_entry_type: 'event', p_scheduled_at: '2024-01-01T00:00:00Z', p_status: 'scheduled', p_created_by: 'user1' }]);
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Create Event Bulk: throws when unauthenticated', async () => {
  mockUser = null;
  const { createEventBulk } = useCalendarForm({ onSuccess: vi.fn() });
  await expect(createEventBulk([])).rejects.toThrow('User not authenticated');
});

test('Update Event: success calls onSuccess', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: null });
  const onSuccess = vi.fn();
  const { updateEvent } = useCalendarForm({ initialCalendar, onSuccess });
  const res = await updateEvent();
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('update_calendar', expect.objectContaining({ p_id: 'cal-1', p_entry_type: 'event' }));
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ title: 'Success' }));
  expect(onSuccess).toHaveBeenCalled();
});

test('Update Event: without initialCalendar returns silently', async () => {
  const { updateEvent } = useCalendarForm({ onSuccess: vi.fn() });
  const res = await updateEvent();
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Event: failure toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Update failed' } });
  const { updateEvent } = useCalendarForm({ initialCalendar, onSuccess: vi.fn() });
  const res = await updateEvent();
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('useEffect loads contacts when beneficiary_id is present', async () => {
  const loadContacts = vi.fn();
  const { } = useCalendarForm({ initialCalendar, loadContacts, onSuccess: vi.fn() });
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  expect(loadContacts).toHaveBeenCalledWith('b1');
});