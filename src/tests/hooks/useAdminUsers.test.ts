import { test, expect, vi, beforeEach } from 'vitest';
import { useAdminUsers } from '@/hooks/useAdminUsers';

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

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));

const { mockInvokeFn } = vi.hoisted(() => ({ mockInvokeFn: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: vi.fn(), functions: { invoke: mockInvokeFn } }, 
}));

let mockProfile: any = { role: 'admin' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));

import { supabase } from '@/integrations/supabase/client';

beforeEach(() => {
  stateSetters.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  mockProfile = { role: 'admin' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
  mockInvokeFn.mockReset().mockResolvedValue({ data: null, error: null });
});

const profileReview = {
  id: 'user-1',
  email: 'user@example.com',
  full_name: 'User One',
  role: 'associate',
  is_active: true,
  entity_id: null,
  division_id: null,
  manager_id: null,
  region_id: null,
  status: 'active',
};

test('Update User Profile: RPC succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_user_profile') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_users_with_profiles') return Promise.resolve({ data: [profileReview], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateUserProfile } = useAdminUsers('', 'all');
  expect(effects).toHaveLength(1);
  await effects.shift()!(); 
  const res = await updateUserProfile('user-1', {
    role: 'manager',
    is_active: false,
    entityId: 'entity-1',
    divisionId: 'division-1',
    managerId: 'manager-1',
    regionId: 'region-1',
  });
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_update_user_profile', {
    p_profile_id: 'user-1',
    p_role: 'manager',
    p_is_active: false,
    p_entity_id: 'entity-1',
    p_division_id: 'division-1',
    p_manager_id: 'manager-1',
    p_region_id: 'region-1',
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_users_with_profiles', {p_query: null, p_role: null});
});

test('Update User Profile: defaults missing fields to null', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_user_profile') return Promise.resolve({ data: true, error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { updateUserProfile } = useAdminUsers('', 'all');
  const res = await updateUserProfile('user-1', { is_active: true });
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_update_user_profile', {
    p_profile_id: 'user-1',
    p_role: null,
    p_is_active: true,
    p_entity_id: null,
    p_division_id: null,
    p_manager_id: null,
    p_region_id: null,
  });
});

test('Update User Profile: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  const { updateUserProfile } = useAdminUsers('', 'all');
  await expect(updateUserProfile('user-1', { role: 'manager' })).rejects.toThrow('Only admins can update user profiles');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update User Profile: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Update failed' } });
  const { updateUserProfile } = useAdminUsers('', 'all');
  const res = await updateUserProfile('user-1', { role: 'manager' });
  expect(res).toEqual({ success: false, error: 'Update failed' });
});

test('Update User Profile: returns failure when RPC result is falsy', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_user_profile') return Promise.resolve({ data: false, error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { updateUserProfile } = useAdminUsers('', 'all');
  const res = await updateUserProfile('user-1', { is_active: false });
  expect(res).toEqual({ success: false, error: 'Failed to update user' });
});

test('Update User Profile: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_user_profile') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: [], error: null });
  });
  const { updateUserProfile } = useAdminUsers('', 'all');
  const res = await updateUserProfile('user-1', { role: 'manager' });
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Update User Profile: updates local state before refetch', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_update_user_profile') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_users_with_profiles') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { updateUserProfile } = useAdminUsers('', 'all');
  await updateUserProfile('user-1', { role: 'manager' });
  expect(stateSetters[0]).toHaveBeenCalled();
  const updater = stateSetters[0].mock.calls[0][0];
  const result = updater([profileReview]);
  expect(result[0].role).toBe('manager');
});

test('Delete User: RPC succeeds, invokes edge function and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_user') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_users_with_profiles') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: null, error: null });
  const { deleteUser } = useAdminUsers('', 'all');
  expect(effects).toHaveLength(1);
  await effects.shift()!(); 
  const res = await deleteUser('user-1');
  expect(res).toEqual({ success: true });
  expect(supabase.rpc).toHaveBeenCalledWith('admin_delete_user', { p_id: 'user-1' });
  expect(mockInvokeFn).toHaveBeenCalledWith('edgeUserDelete', { body: { userId: 'user-1' } });
  expect(supabase.rpc).toHaveBeenCalledWith('get_users_with_profiles', {p_query: null, p_role: null});
});

test('Delete User: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  const { deleteUser } = useAdminUsers('', 'all');
  await expect(deleteUser('user-1')).rejects.toThrow('Only admins can delete users');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Delete User: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteUser } = useAdminUsers('', 'all');
  const res = await deleteUser('user-1');
  expect(res).toEqual({ success: false, error: 'Delete failed' });
});

test('Delete User: returns failure when RPC data is false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: false, error: null });
  const { deleteUser } = useAdminUsers('', 'all');
  const res = await deleteUser('user-1');
  expect(res).toEqual({ success: false, error: 'Delete failed' });
});

test('Delete User: surfaces edge function failure via toast', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_user') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_users_with_profiles') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: null, error: { message: 'Edge failure' } });
  const { deleteUser } = useAdminUsers('', 'all');
  const res = await deleteUser('user-1');
  expect(res).toEqual({ success: false, error: 'Edge failure' });
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Edge failure', variant: 'destructive' });
});

test('Delete User: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_delete_user') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: [], error: null });
  });
  const { deleteUser } = useAdminUsers('', 'all');
  const res = await deleteUser('user-1');
  expect(res).toEqual({ success: false, error: 'Network failure' });
});

test('Refetch success updates profiles and clears error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [profileReview], error: null });
  const { refetch } = useAdminUsers('', 'all');
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([profileReview]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(stateSetters[2]).toHaveBeenCalledWith(null);
});

test('Refetch failure sets error, clears profiles and loading', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useAdminUsers('', 'all');
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([]);
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});

test('Refetch trims query and maps role filter', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [], error: null });
  const { refetch } = useAdminUsers('  bob  ', 'Associate');
  await refetch();
  expect(supabase.rpc).toHaveBeenCalledWith('get_users_with_profiles', {
    p_query: 'bob',
    p_role: 'associate',
  });
});

test('Refetch sends null query for blank input and null role for unknown filter', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [], error: null });
  const { refetch } = useAdminUsers('   ', 'nonexistent');
  await refetch();
  expect(supabase.rpc).toHaveBeenCalledWith('get_users_with_profiles', {
    p_query: null,
    p_role: null,
  });
});