import { test, expect, vi, beforeEach } from 'vitest';
import { useEntitySettings } from '@/hooks/useEntitySettings';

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

let mockEntities: any = [{ id: 'e1' }];
vi.mock('@/hooks/useEntities', () => ({ useEntities: () => ({ entities: mockEntities }) }));

import { supabase } from '@/integrations/supabase/client';

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {});
  mockEntities = [{ id: 'e1' }];
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
});

test('Fetch Settings: returns settings map and sets state', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [{ setting_key: 'contact_notify', setting_value: 'a@b.c' }, { setting_key: 'contact_ban', setting_value: 'x' }], error: null });
  const { fetchSettings } = useEntitySettings();
  const res = await fetchSettings('e1');
  expect(supabase.rpc).toHaveBeenCalledWith('get_entity_settings', { p_entity_id: 'e1' });
  expect(res).toEqual({ contact_notify: 'a@b.c', contact_ban: 'x' });
  const updater = stateSetters[0].mock.calls[0][0];
  expect(updater({})).toEqual({ e1: { contact_notify: 'a@b.c', contact_ban: 'x' } });
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Fetch Settings: ignores empty entity_id', async () => {
  const { fetchSettings } = useEntitySettings();
  const res = await fetchSettings('');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Fetch Settings: error toasts and returns undefined', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { fetchSettings } = useEntitySettings();
  const res = await fetchSettings('e1');
  expect(res).toBeUndefined();
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Setting: succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'upsert_entity_setting') return Promise.resolve({ data: null, error: null });
    if (fn === 'get_entity_settings') return Promise.resolve({ data: [{ setting_key: 'contact_notify', setting_value: 'b@c.d' }], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateSetting } = useEntitySettings();
  const res = await updateSetting('e1', 'contact_notify', 'b@c.d');
  expect(supabase.rpc).toHaveBeenCalledWith('upsert_entity_setting', { p_entity_id: 'e1', p_setting_key: 'contact_notify', p_setting_value: 'b@c.d' });
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('get_entity_settings', { p_entity_id: 'e1' });
});

test('Update Setting: no entities returns undefined without RPC', async () => {
  mockEntities = null;
  const { updateSetting } = useEntitySettings();
  const res = await updateSetting('e1', 'contact_notify', 'b@c.d');
  expect(res).toBeUndefined();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Setting: error toasts and returns failure', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Upsert failed' } });
  const { updateSetting } = useEntitySettings();
  const res = await updateSetting('e1', 'contact_notify', 'b@c.d');
  expect(res).toEqual({ success: false, error: 'Upsert failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});
