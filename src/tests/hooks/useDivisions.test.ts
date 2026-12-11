import { test, expect, vi, beforeEach } from 'vitest';
import { useDivisions } from '@/hooks/useDivisions';

const stateSetters: any[] = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn(),
}));

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const division = {
  id: 'division-1',
  name: 'Food Bank',
  manager_id: 'manager_uuid',
  head_id: 'head_uuid',
  entity_id: 'entity-1',
  street_address: '123 Foo Street',
  postcode: '1234',
  region_id: 'region_uuid',
  is_active: true,
  created_at: 'now'
};


test('Create Division: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_division') return Promise.resolve({ data: 'division-1', success: true });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: [division], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res).toEqual({divisionId: 'division-1', success: true});
  expect(supabase.rpc).toHaveBeenCalledWith('create_division', {
    p_name: 'Food Bank',
    p_entity_id: 'entity-1',
    p_street_address: '123 Foo Street',
    p_postcode: '1234',
    p_region_id: 'region_uuid',
    p_head_id: 'head_uuid',
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_divisions_by_entity', {p_entity_id: null});
});

test('Create Division: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Failed to create' } });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res).toEqual({ success: false, error: 'Failed to create' });
});

test('Create Division: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_division') return Promise.resolve({ data: 'division-1', success: true });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res).toEqual({ divisionId: 'division-1', success: true });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Create Division: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_division') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Create Division: violation mapped result (division FK)', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'division_divisions_id_fkey', code: '23503' } });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res.success).toBe(false);
  expect(res.error).toBe('The selected division does not exist or has been deleted');
});

test('Create Division: permission violation mapped result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'permission denied for table divisions', code: '42501' } });
  const { createDivision } = useDivisions();
  const res = await createDivision('Food Bank', 'entity-1', '123 Foo Street', '1234', 'region_uuid', 'head_uuid');
  expect(res).toEqual({ success: false, error: 'You may not have the required permissions to perform this action' });
});

test('Update Division: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_division') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: [division], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateDivision } = useDivisions();
  const res = await updateDivision('division-1', 'Updated', '123 Foo Street', '1234', 'region_uuid', 'entity-1', 'head_uuid');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('update_division', {
    p_id: 'division-1',
    p_name: 'Updated',
    p_entity_id: 'entity-1',
    p_street_address: '123 Foo Street',
    p_postcode: '1234',
    p_region_id: 'region_uuid',
    p_head_id: 'head_uuid',
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_divisions_by_entity', { p_entity_id: null });
});

test('Update Division: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Failed to update' } });
  const { updateDivision } = useDivisions();
  const res = await updateDivision('division-1', 'Updated', null, null, 'region_uuid', 'entity-1');
  expect(res).toEqual({ data: null, error: 'Failed to update' });
});

test('Update Division: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_division') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateDivision } = useDivisions();
  const res = await updateDivision('division-1', 'Updated', '123 Foo Street', '1234', 'region_uuid', 'entity-1', 'head_uuid');
  expect(res).toEqual({ success: true });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Update Division: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_division') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { updateDivision } = useDivisions();
  const res = await updateDivision('division-1', 'Updated', null, null, 'region_uuid', 'entity-1');
  expect(res).toEqual({ data: null, error: 'Network failure' });
});

test('Update Division: violation mapped result (division FK)', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'division_divisions_id_fkey', code: '23503' } });
  const { updateDivision } = useDivisions();
  const res = await updateDivision('division-1', 'Updated', null, null, 'region_uuid', 'entity-1');
  expect(res.error).toBe('The selected division does not exist or has been deleted');
});

test('Delete Division: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_division') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteDivision } = useDivisions();
  const res = await deleteDivision('division-1');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('delete_division', { p_id: 'division-1' });
  expect(supabase.rpc).toHaveBeenCalledWith('get_divisions_by_entity', { p_entity_id: null });
});

test('Delete Division: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Failed to delete' } });
  const { deleteDivision } = useDivisions();
  const res = await deleteDivision('division-1');
  expect(res).toEqual({ success: false, error: 'Failed to delete' });
});

test('Delete Division: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_division') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_divisions_by_entity') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteDivision } = useDivisions();
  const res = await deleteDivision('division-1');
  expect(res).toEqual({ success: true });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Delete Division: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_division') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteDivision } = useDivisions();
  const res = await deleteDivision('division-1');
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('divManagerCheck: admin bypasses check', async () => {
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('division-1', 'admin');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('divManagerCheck: head bypasses check', async () => {
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('division-1', 'head');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('divManagerCheck: non-admin with id succeeds', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: 'manager-1', error: null });
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('division-1', 'user');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('get_manager_by_division', { p_division_id: 'division-1' });
});

test('divManagerCheck: non-admin without id errors', async () => {
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('', 'user');
  expect(res).toEqual({ success: false });
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Users with this role must be assigned to a branch', variant: 'destructive' });
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('divManagerCheck: RPC error toasts no-manager message', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'The selected division has no manager. Please assign one first' } });
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('division-1', 'user');
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'The selected division has no manager. Please assign one first', variant: 'destructive' });
});

test('divManagerCheck: null manager data fails', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: null });
  const { divManagerCheck } = useDivisions();
  const res = await divManagerCheck('division-1', 'user');
  expect(res.success).toBe(false);
});

test('Refetch success updates divisions and clears error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [division], error: null });
  const { refetch } = useDivisions();
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([division]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(stateSetters[2]).toHaveBeenCalledWith(undefined);
});

test('Refetch failure sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useDivisions();
  await refetch();
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});