import { test, expect, vi, beforeEach } from 'vitest';
import { useTasks } from '@/hooks/useTasks';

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

beforeEach(() => {
  stateSetters.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: null, error: null });
});

import { supabase } from '@/integrations/supabase/client';

const task = {
  id: 'task-1',
  entry_type: 'event',
  beneficiary_id: 'b1',
  scheduled_at: '2027-01-01T00:00:00Z',
  status: 'scheduled',
  created_by: 'user1',
  created_at: '2027-01-01T00:00:00Z',
};

test('mount fetches tasks and clears loading', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [task], error: null });
  const { tasks } = useTasks();
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  expect(supabase.rpc).toHaveBeenCalledWith('get_tasks');
  expect(stateSetters[0]).toHaveBeenCalledWith([task]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});

test('mount fetch failure toasts', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetch } = useTasks();
  await fetch();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Fetch failed' }));
});

test('updateStatus success marks and toasts', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: null });
  const { updateStatus } = useTasks();
  const res = await updateStatus('task-1', 'done');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('update_calendar_status', { p_id: 'task-1', p_status: 'done' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ title: 'Success', description: 'Marked done' }));
});

test('updateStatus failure toasts and returns error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Status update failed' } });
  const { updateStatus } = useTasks();
  const res = await updateStatus('task-1', 'done');
  expect(res.success).toBe(false);
  expect(res.error).toBe('Status update failed');
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Status update failed' }));
});

test('updateStatus violation message mapped', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'contacts_days_day_of_week_check', code: '23514' } });
  const { updateStatus } = useTasks();
  const res = await updateStatus('task-1', 'done');
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive', description: 'Day of week value is not within the expected range. Contact your administrator' }));
});

test('deleteTask success deletes, toasts and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_calendar') return Promise.resolve({ data: null, error: null });
    if (fn === 'get_tasks') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteTask } = useTasks();
  const res = await deleteTask('task-1');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('delete_calendar', { p_id: 'task-1' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ title: 'Deleted' }));
  expect(supabase.rpc).toHaveBeenCalledWith('get_tasks');
});

test('deleteTask failure toasts and returns error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteTask } = useTasks();
  const res = await deleteTask('task-1');
  expect(res.success).toBe(false);
  expect(res.error).toBe('Delete failed');
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});