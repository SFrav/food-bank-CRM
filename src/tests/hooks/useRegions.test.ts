import { test, expect, vi, beforeEach } from 'vitest';
import { useRegions } from '@/hooks/useRegions';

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

const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() })); //Only really required if the mock function is called in a test. This also passes but revised for consistency with other files: `const mockToastFn = vi.fn();`
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
let mockIsAdmin: boolean = true;
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile, isAdmin: mockIsAdmin }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  mockIsAdmin = true;
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const region = {
  id: 'region-1',
  country_id: 'country-1',
  country_name: 'Country',
  name: 'Region',
  code: 'R-001',
  is_active: true,
  created_by: 'user1',
  created_at: 'now',
  updated_at: 'now',
};

test('Create Region: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_region') return Promise.resolve({ data: 'region-1', error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: [region], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { createRegion } = useRegions();
  expect(effects).toHaveLength(1);
  await effects.shift()!(); 
  const res = await createRegion('Region', 'R-001', 'country-1');
  expect(res).toEqual({ data: 'region-1', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('create_region', {
    p_country_id: 'country-1',
    p_name: 'Region',
    p_code: 'R-001',
  });
  expect(mockToastFn).not.toHaveBeenCalled();
  expect(supabase.rpc).toHaveBeenCalledWith('get_regions');
});

test('Create Region: defaults code', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_region') return Promise.resolve({ data: 'region-2', error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { createRegion } = useRegions();
  const res = await createRegion('Region2', null, 'country-1');
  expect(res).toEqual({ data: 'region-2', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('create_region', {
    p_country_id: 'country-1',
    p_name: 'Region2',
    p_code: null,
  });
});

test('Create Region: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  mockIsAdmin = false;
  const { createRegion } = useRegions();
  await expect(createRegion('Region', 'R-001', 'country-1')).rejects.toThrow('Only admins can create regions');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Create Region: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'RPC failure' } });
  mockIsAdmin = true;
  const { createRegion } = useRegions();
  const res = await createRegion('Region', 'R-001','country-1');
  expect(res).toEqual({ data: null, error: 'RPC failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Create Region: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_region') return Promise.resolve({ data: 'region-1', error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { createRegion } = useRegions();
  const res = await createRegion('Region', 'R-001', 'country-1');
  expect(res).toEqual({ data: 'region-1', error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Create Region: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_region') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { createRegion } = useRegions();
  const res = await createRegion('Region', 'R-001', 'country-1');
  expect(res).toEqual({ data: null, error: 'Network failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Region: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_region') return Promise.resolve({ data: { id: 'region-1' }, error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: [region], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateRegion } = useRegions();
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  const res = await updateRegion('region-1', 'country-1', 'Updated', 'UP', false);
  expect(res).toEqual({ data: {id: 'region-1'}, error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('update_region', {
    p_id: 'region-1',
    p_country_id: 'country-1',
    p_name: 'Updated',
    p_code: 'UP',
    p_is_active: false,
  });
  expect(mockToastFn).not.toHaveBeenCalled();
  expect(supabase.rpc).toHaveBeenCalledWith('get_regions');
});

test('Update Region: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  mockIsAdmin = false;
  const { updateRegion } = useRegions();
  await expect(updateRegion('region-1', 'country-1', 'Updated', null, null)).rejects.toThrow('Only admins can update regions');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Region: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Update failed' } });
  mockIsAdmin = true;
  const { updateRegion } = useRegions();
  const res = await updateRegion('region-1', 'country-1', 'Updated', null, null);
  expect(res).toEqual({ data: null, error: 'Update failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Region: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_region') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateRegion } = useRegions();
  const res = await updateRegion('region-1', 'country-1', 'Updated', null, false);
  expect(res).toEqual({ data: true, error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Update Region: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_region') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { updateRegion } = useRegions();
  const res = await updateRegion('region-1', 'country-1', 'Updated', null, null);
  expect(res).toEqual({ data: null, error: 'Network failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Delete Region: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_region') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteRegion } = useRegions();
  const res = await deleteRegion('region-1');
  expect(res).toEqual({ error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('delete_region', { p_id: 'region-1' });
  expect(supabase.rpc).toHaveBeenCalledWith('get_regions');
});

test('Delete Region: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteRegion } = useRegions();
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  const res = await deleteRegion('region-1');
  expect(res).toEqual({ error: 'Delete failed' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Delete Region: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_region') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_regions') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteRegion } = useRegions();
  const res = await deleteRegion('region-1');
  expect(res).toEqual({ error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Delete Region: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_region') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteRegion } = useRegions();
  const res = await deleteRegion('region-1');
  expect(res).toEqual({ error: 'Network failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Refetch success updates regions and clears error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [region], error: null });
  const { refetch } = useRegions();
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([region]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(stateSetters[2]).toHaveBeenCalledWith(undefined);
});

test('Refetch failure sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useRegions();
  await refetch();
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});