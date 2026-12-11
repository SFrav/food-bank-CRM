import { test, expect, vi, beforeEach } from 'vitest';
import { useEntities } from '@/hooks/useEntities';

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


const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() })); //Only really required if the mock function is called in a test. This also passes but revised for consistency with other files: `const mockToastFn = vi.fn();`
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const entity = {
  id: 'entity-1',
  country_id: 'country-1',
  country_name: 'Country',
  name: 'Entity',
  code: 'E-001',
  is_active: true,
  is_referrer: false,
  created_by: 'user1',
  created_at: 'now',
  updated_at: 'now',
};

test('Create Entity: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_create_entity') return Promise.resolve({ data: 'entity-1', error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: [entity], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { createEntity } = useEntities();
  const res = await createEntity('country-1', 'Entity', 'E-001', false);
  expect(res).toEqual({ entityId: 'entity-1', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_create_entity', {
    p_country_id: 'country-1',
    p_name: 'Entity',
    p_code: 'E-001',
    p_referrer: false,
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_entities');
});

test('Create Entity: defaults code and referrer', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_create_entity') return Promise.resolve({ data: 'entity-2', error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { createEntity } = useEntities();
  const res = await createEntity('country-1', 'Entity2');
  expect(res).toEqual({ entityId: 'entity-2', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_create_entity', {
    p_country_id: 'country-1',
    p_name: 'Entity2',
    p_code: null,
    p_referrer: false,
  });
});

test('Create Entity: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  const { createEntity } = useEntities();
  await expect(createEntity('country-1', 'Entity')).rejects.toThrow('Only admins can create entities');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Create Entity: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'RPC failure' } });
  const { createEntity } = useEntities();
  const res = await createEntity('country-1', 'Entity', 'E-001', true);
  expect(res).toEqual({ data: null, error: 'RPC failure' });
});

test('Create Entity: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_create_entity') return Promise.resolve({ data: 'entity-1', error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { createEntity } = useEntities();
  const res = await createEntity('country-1', 'Entity');
  expect(res).toEqual({ entityId: 'entity-1', error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Create Entity: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_create_entity') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { createEntity } = useEntities();
  const res = await createEntity('country-1', 'Entity');
  expect(res).toEqual({ data: null, error: 'Network failure' });
});

test('Update Entity: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_entity') return Promise.resolve({ data: { id: 'entity-1' }, error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: [entity], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateEntity } = useEntities();
  const res = await updateEntity('entity-1', { name: 'Updated', code: 'UP', is_active: false });
  expect(res).toEqual({ success: true, error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_update_entity', {
    p_entity_id: 'entity-1',
    p_name: 'Updated',
    p_code: 'UP',
    p_is_active: false,
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_entities');
});

test('Update Entity: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  const { updateEntity } = useEntities();
  await expect(updateEntity('entity-1', { name: 'Updated' })).rejects.toThrow('Only admins can update entities');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Entity: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Update failed' } });
  const { updateEntity } = useEntities();
  const res = await updateEntity('entity-1', { name: 'Updated' });
  expect(res).toEqual({ success: false, error: 'Update failed' });
});

test('Update Entity: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_entity') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateEntity } = useEntities();
  const res = await updateEntity('entity-1', { is_active: false });
  expect(res).toEqual({ success: true, error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Update Entity: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_entity') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { updateEntity } = useEntities();
  const res = await updateEntity('entity-1', { code: 'UP' });
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Delete Entity: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_entity') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteEntity } = useEntities();
  const res = await deleteEntity('entity-1');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_delete_entity', { p_entity_id: 'entity-1' });
  expect(supabase.rpc).toHaveBeenCalledWith('get_entities');
});

test('Delete Entity: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteEntity } = useEntities();
  const res = await deleteEntity('entity-1');
  expect(res).toEqual({ success: false, error: 'Delete failed' });
});

test('Delete Entity: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_entity') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_entities') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteEntity } = useEntities();
  const res = await deleteEntity('entity-1');
  expect(res).toEqual({ success: true });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Delete Entity: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_entity') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  const { deleteEntity } = useEntities();
  const res = await deleteEntity('entity-1');
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Refetch success updates entities and clears error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [entity], error: null });
  const { refetch } = useEntities();
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([entity]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(stateSetters[2]).toHaveBeenCalledWith(null);
});

test('Refetch failure sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useEntities();
  await refetch();
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});