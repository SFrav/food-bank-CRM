import { test, expect, vi, beforeEach } from 'vitest';
import { useDivisionClosed } from '@/hooks/useDivisionClosed';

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

const closed = { id: 'c1', division_id: 'd1', date: '2027-01-01' };

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: null, error: null });
});

test('Fetch Closed: returns rows and sets state (merging without duplicates)', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [closed], error: null });
  const { fetchClosed } = useDivisionClosed();
  const res = await fetchClosed('d1');
  expect(supabase.rpc).toHaveBeenCalledWith('get_division_closed', { p_division_id: 'd1' });
  expect(res).toEqual([closed]);
  const updater = stateSetters[0].mock.calls[0][0];
  const prev = [{ id: 'old', division_id: 'd1', date: '2026-01-01' }, { id: 'other', division_id: 'd2', date: '2026-02-02' }];
  expect(updater(prev)).toEqual([{ id: 'other', division_id: 'd2', date: '2026-02-02' }, closed]);
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Fetch Closed: ignores empty divisionId', async () => {
  const { fetchClosed } = useDivisionClosed();
  const res = await fetchClosed('');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Fetch Closed: error toasts and returns undefined', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetchClosed } = useDivisionClosed();
  const res = await fetchClosed('d1');
  expect(res).toBeUndefined();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});

test('Create Closed: success returns success and calls RPC', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: 'c1', error: null });
  const { createClosed } = useDivisionClosed();
  const res = await createClosed('d1', '2027-01-01');
  expect(supabase.rpc).toHaveBeenCalledWith('create_division_closed', { p_division_id: 'd1', p_date: '2027-01-01' });
  expect(res).toEqual({ success: true });
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Create Closed: error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Create failed' } });
  const { createClosed } = useDivisionClosed();
  const res = await createClosed('d1', '2027-01-01');
  expect(res).toEqual({ success: false, error: 'Create failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Create Closed: network rejection returns failure', async () => {
  (supabase.rpc as any).mockRejectedValue(new Error('Network failure'));
  const { createClosed } = useDivisionClosed();
  const res = await createClosed('d1', '2027-01-01');
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Update Closed: success returns success and calls RPC', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: null });
  const { updateClosed } = useDivisionClosed();
  const res = await updateClosed('c1', '2027-02-01');
  expect(supabase.rpc).toHaveBeenCalledWith('update_division_closed', { p_id: 'c1', p_date: '2027-02-01' });
  expect(res).toEqual({ success: true });
});

test('Update Closed: error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: { message: 'Update failed' } });
  const { updateClosed } = useDivisionClosed();
  const res = await updateClosed('c1', '2027-02-01');
  expect(res).toEqual({ success: false, error: 'Update failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Delete Closed: success returns success and calls RPC', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: null });
  const { deleteClosed } = useDivisionClosed();
  const res = await deleteClosed('c1');
  expect(supabase.rpc).toHaveBeenCalledWith('delete_division_closed', { p_id: 'c1' });
  expect(res).toEqual({ success: true });
});

test('Delete Closed: error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: { message: 'Delete failed' } });
  const { deleteClosed } = useDivisionClosed();
  const res = await deleteClosed('c1');
  expect(res).toEqual({ success: false, error: 'Delete failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});