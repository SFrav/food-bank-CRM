import { test, expect, vi, beforeEach } from 'vitest';
import { useApprove } from '@/hooks/useApprove';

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

const { mockInvokeFn } = vi.hoisted(() => ({ mockInvokeFn: vi.fn() }));
vi.mock('@/integrations/supabase/client', () => ({
  supabase: { rpc: vi.fn(), functions: { invoke: mockInvokeFn } },
}));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

const mockDispatchEvent = vi.fn();
vi.stubGlobal('window', { dispatchEvent: mockDispatchEvent });
vi.stubGlobal('CustomEvent', class CustomEvent {
  type: string;
  constructor(type: string, _init?: unknown) {
    this.type = type;
  }
});

import { supabase } from '@/integrations/supabase/client';

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'log').mockImplementation(() => {});
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
  mockInvokeFn.mockReset().mockResolvedValue({ data: null, error: null });
});

const holdingUser = {
  id: 'hu-1',
  email: 'emma@example.com',
  full_name: 'Emma Example',
  role: 'associate',
  country_id: 'country-1',
  region_id: 'region-1',
  entity_id: null,
  created_at: 'now',
};

const entity = {
  id: 'entity-1',
  country_id: 'country-1',
  country_name: 'Country',
  region_id: 'region-1',
  region_name: 'Region',
  name: 'Entity',
  code: 'E-001',
  head_id: 'user-1',
  is_referrer: false,
  created_at: 'now',
};

const combined = {
  id: 'hu-1',
  email: 'emma@example.com',
  full_name: 'Emma Example',
  role: 'associate',
  country_id: 'country-1',
  region_id: 'region-1',
  entity_id: null,
  entity_name: null,
  entity_code: null,
  entity_is_referrer: null,
  created_at: 'now',
};

test('Approve User: edgeAuth invoked, approve_new_user succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    if (fn === 'get_holding_entities') return Promise.resolve({ data: [entity], error: null });
    if (fn === 'get_holding_combined') return Promise.resolve({ data: [combined], error: null });
    if (fn === 'approve_new_user') return Promise.resolve({ data: [{ success: true, error_msg: null }], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: { id: 'auth-1' }, error: null });

  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');

  expect(res).toBe(true);
  expect(mockInvokeFn).toHaveBeenCalledWith('edgeAuth', {
    body: expect.objectContaining({
      email: 'emma@example.com',
      password: expect.any(String),
      full_name: 'Emma Example',
    }),
    headers: { 'Content-Type': 'application/json' },
  });
  expect(supabase.rpc).toHaveBeenCalledWith('approve_new_user', {
    p_holding_user_id: 'hu-1',
    p_auth_id: 'auth-1',
    p_full_name: null,
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_users');
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_entities');
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_combined', { p_id: null });
  expect(mockDispatchEvent).toHaveBeenCalledTimes(1);
  expect(mockDispatchEvent.mock.calls[0][0].type).toBe('holding-updated');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Approved',
    description: 'User successfully approved',
    variant: 'default',
  });
  expect(stateSetters[3]).toHaveBeenCalledWith(true);
  expect(stateSetters[3]).toHaveBeenLastCalledWith(false);
});

test('Approve User: rejects non-admin before RPC or edge function', async () => {
  mockProfile = { role: 'associate' };
  const { approveUser } = useApprove();
  await expect(approveUser('hu-1')).rejects.toThrow('Only admins can approve users');
  expect(supabase.rpc).not.toHaveBeenCalled();
  expect(mockInvokeFn).not.toHaveBeenCalled();
});

test('Approve User: returns false when holding user not found', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [], error: null });
  const { approveUser } = useApprove();
  const res = await approveUser('missing-id');
  expect(res).toBe(false);
  expect(mockInvokeFn).not.toHaveBeenCalled();
  expect(supabase.rpc).not.toHaveBeenCalledWith('approve_new_user', expect.anything());
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Approve User: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
  expect(mockInvokeFn).not.toHaveBeenCalled();
});

test('Approve User: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation(() => Promise.reject(new Error('Network failure')));
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
});

test('Approve User: surfaces edgeAuth failure and skips approve_new_user', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    return Promise.resolve({ data: [], error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: null, error: { message: 'Edge failure' } });
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
  expect(supabase.rpc).not.toHaveBeenCalledWith('approve_new_user', expect.anything());
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Approval Failed',
    description: 'Edge failure',
    variant: 'destructive',
  });
});

test('Approve User: returns false when edge function returns no user id', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    return Promise.resolve({ data: [], error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: { id: null }, error: null });
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
  expect(supabase.rpc).not.toHaveBeenCalledWith('approve_new_user', expect.anything());
});

test('Approve User: returns RPC error result from approve_new_user', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    if (fn === 'approve_new_user') return Promise.resolve({ data: null, error: { message: 'Approval failed' } });
    return Promise.resolve({ data: [], error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: { id: 'auth-1' }, error: null });
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Approval Failed',
    description: 'Approval failed',
    variant: 'destructive',
  });
});

test('Approve User: returns false when approve_new_user reports failure', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    if (fn === 'approve_new_user') return Promise.resolve({ data: [{ success: false, error_msg: 'Bad approval' }], error: null });
    return Promise.resolve({ data: [], error: null });
  });
  mockInvokeFn.mockResolvedValue({ data: { id: 'auth-1' }, error: null });
  const { approveUser } = useApprove();
  const res = await approveUser('hu-1');
  expect(res).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Approval Failed',
    description: 'Bad approval',
    variant: 'destructive',
  });
});

test('Delete Holding: RPC succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_holding') return Promise.resolve({ data: true, error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { deleteHolding } = useApprove();
  const res = await deleteHolding('hu-1');
  expect(res).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('delete_holding', { p_user_id: 'hu-1' });
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_users');
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_entities');
  expect(supabase.rpc).toHaveBeenCalledWith('get_holding_combined', { p_id: null });
  expect(mockDispatchEvent).toHaveBeenCalledTimes(1);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Deleted',
    description: 'Application successfully removed',
    variant: 'default',
  });
});

test('Delete Holding: rejects unauthorised before RPC', async () => {
  mockProfile = { role: 'associate' };
  const { deleteHolding } = useApprove();
  await expect(deleteHolding('hu-1')).rejects.toThrow('Only admins, head and managers can delete applications');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Delete Holding: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Delete failed' } });
  const { deleteHolding } = useApprove();
  const res = await deleteHolding('hu-1');
  expect(res).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Delete Holding: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation(() => Promise.reject(new Error('Network failure')));
  const { deleteHolding } = useApprove();
  const res = await deleteHolding('hu-1');
  expect(res).toBe(false);
});

test('Delete Holding: still succeeds and skips toast when RPC data is falsy', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'delete_holding') return Promise.resolve({ data: false, error: null });
    return Promise.resolve({ data: [], error: null });
  });
  const { deleteHolding } = useApprove();
  const res = await deleteHolding('hu-1');
  expect(res).toBe(true);
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Refetch success updates lists and clears error and loading', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_holding_users') return Promise.resolve({ data: [holdingUser], error: null });
    if (fn === 'get_holding_entities') return Promise.resolve({ data: [entity], error: null });
    if (fn === 'get_holding_combined') return Promise.resolve({ data: [combined], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { refetch } = useApprove();
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([holdingUser]);
  expect(stateSetters[1]).toHaveBeenCalledWith([entity]);
  expect(stateSetters[2]).toHaveBeenCalledWith([combined]);
  expect(stateSetters[4]).toHaveBeenLastCalledWith(null);
  expect(stateSetters[3]).toHaveBeenCalledWith(true);
  expect(stateSetters[3]).toHaveBeenLastCalledWith(false);
});

test('Refetch failure sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useApprove();
  await refetch();
  expect(stateSetters[4]).toHaveBeenLastCalledWith('Fetch failed');
  expect(stateSetters[3]).toHaveBeenLastCalledWith(false);
});