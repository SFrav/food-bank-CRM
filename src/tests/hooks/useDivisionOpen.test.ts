import { test, expect, vi, beforeEach } from 'vitest';
import { useDivisionOpen } from '@/hooks/useDivisionOpen';

const stateSetters: any[] = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
}));

const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() }));
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

import { supabase } from '@/integrations/supabase/client';

const rows = [
  { id: 'o1', day_of_week: 1, is_open: true, open_time: '09:00', close_time: '17:00' },
  { id: 'o2', day_of_week: 3, is_open: false, open_time: null, close_time: null },
];

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
});

test('Fetch Open: builds local map keyed by day_of_week', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: rows, error: null });
  const { fetchOpen } = useDivisionOpen();
  const res = await fetchOpen('d1');
  expect(supabase.rpc).toHaveBeenCalledWith('get_division_open', { p_division_id: 'd1' });
  expect(res).toEqual({ 1: rows[0], 3: rows[1] });
  expect(stateSetters[0]).toHaveBeenCalled();
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Fetch Open: ignores empty division_id', async () => {
  const { fetchOpen } = useDivisionOpen();
  const res = await fetchOpen('');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Fetch Open: error toasts and returns undefined', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetchOpen } = useDivisionOpen();
  const res = await fetchOpen('d1');
  expect(res).toBeUndefined();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Open: succeeds, floors day, refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'upsert_division_open') return Promise.resolve({ error: null });
    if (fn === 'get_division_open') return Promise.resolve({ data: rows, error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateOpen } = useDivisionOpen();
  const res = await updateOpen('d1', 2.7, true, '09:00', '17:00');
  expect(supabase.rpc).toHaveBeenCalledWith('upsert_division_open', {
    p_division_id: 'd1',
    p_day_of_week: 2,
    p_is_open: true,
    p_open_time: '09:00',
    p_close_time: '17:00',
  });
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('get_division_open', { p_division_id: 'd1' });
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Update Open: RPC error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: { message: 'Upsert failed' } });
  const { updateOpen } = useDivisionOpen();
  const res = await updateOpen('d1', 1, true, '09:00', '17:00');
  expect(res).toEqual({ success: false, error: 'Upsert failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Open: rejection returns failure', async () => {
  (supabase.rpc as any).mockRejectedValue(new Error('Network failure'));
  const { updateOpen } = useDivisionOpen();
  const res = await updateOpen('d1', 1, true, null, null);
  expect(res).toEqual({ success: false, error: 'Network failure' });
});