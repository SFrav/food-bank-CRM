import { test, expect, vi, beforeEach } from 'vitest';
import { useDivisionSettings } from '@/hooks/useDivisionSettings';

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

let mockDivisions: any = [{ id: 'd1' }];
vi.mock('@/hooks/useDivisions', () => ({ useDivisions: () => ({ divisions: mockDivisions }) }));

import { supabase } from '@/integrations/supabase/client';

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  mockDivisions = [{ id: 'd1' }];
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
});

test('Fetch Settings: returns settings map and sets state', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [{ setting_key: 'fee', setting_value: '10' }, { setting_key: 'frequency', setting_value: 'weekly' }], error: null });
  const { fetchSettings } = useDivisionSettings();
  const res = await fetchSettings('d1');
  expect(supabase.rpc).toHaveBeenCalledWith('get_division_settings', { p_division_id: 'd1' });
  expect(res).toEqual({ fee: '10', frequency: 'weekly' });
  const updater = stateSetters[0].mock.calls[0][0];
  expect(updater({})).toEqual({ d1: { fee: '10', frequency: 'weekly' } });
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Fetch Settings: ignores empty divisionId', async () => {
  const { fetchSettings } = useDivisionSettings();
  const res = await fetchSettings('');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Fetch Settings: error toasts and returns undefined', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetchSettings } = useDivisionSettings();
  const res = await fetchSettings('d1');
  expect(res).toBeUndefined();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Setting: succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'upsert_division_setting') return Promise.resolve({ data: null, error: null });
    if (fn === 'get_division_settings') return Promise.resolve({ data: [{ setting_key: 'fee', setting_value: '20' }], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateSetting } = useDivisionSettings();
  const res = await updateSetting('d1', 'fee', '20');
  expect(supabase.rpc).toHaveBeenCalledWith('upsert_division_setting', { p_division_id: 'd1', p_setting_key: 'fee', p_setting_value: '20' });
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('get_division_settings', { p_division_id: 'd1' });
});

test('Update Setting: no divisions returns undefined without RPC', async () => {
  mockDivisions = null;
  const { updateSetting } = useDivisionSettings();
  const res = await updateSetting('d1', 'fee', '20');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Setting: error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Upsert failed' } });
  const { updateSetting } = useDivisionSettings();
  const res = await updateSetting('d1', 'fee', '20');
  expect(res).toEqual({ success: false, error: 'Upsert failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});