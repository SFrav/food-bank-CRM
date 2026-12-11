import { test, expect, vi, beforeEach } from 'vitest';
import { useAuditLogs } from '@/hooks/useAuditLogs';

const stateSetters: any[] = [];
const stateValues: any[] = [];
const effects: Array<() => void> = [];

vi.mock('react', () => ({
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateValues[idx] = init;
    stateSetters[idx] = vi.fn((v: any) => { stateValues[idx] = v; });
    return [stateValues[idx], stateSetters[idx]];
  },
  useEffect: vi.fn((fn) => { effects.push(fn); }),
}));

vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

const flush = () => new Promise((r) => setTimeout(r, 0));

// Order: 0 auditLogs, 1 loading, 2 error, 3 currentPage, 4 totalPages
const auditLogsSetter = () => stateSetters[0];
const loadingSetter = () => stateSetters[1];
const errorSetter = () => stateSetters[2];
const currentPageSetter = () => stateSetters[3];
const totalPagesSetter = () => stateSetters[4];
const setterCalls = (i: number) => stateSetters[i].mock.calls.map((c: any[]) => c[0]);

const expectLoadingCycle = () => {
  const calls = setterCalls(1);
  expect(calls[0]).toBe(true);
  expect(calls[calls.length - 1]).toBe(false);
};

beforeEach(() => {
  stateSetters.length = 0;
  stateValues.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ data: [], error: null });
});

import { supabase } from '@/integrations/supabase/client';

const baseLog = {
  id: 'log-1',
  entity_id: 'entity-1',
  user_id: 'user1',
  action_type: 'create',
  table_name: 'contacts',
  record_id: 'contact-1',
  old_values: { a: 1 },
  new_values: { b: 2 },
  metadata: null,
  ip_address: null,
  user_agent: null,
  created_at: '2027-01-01T00:00:00Z',
  session_id: null,
  user_role: 'admin',
  user_name: 'Alice',
  entity_name: 'Entity A',
};

test('Mount (admin): fetches logs and toggles loading true then false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [baseLog], error: null, count: 1 });
  useAuditLogs({}, 5);
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  await flush();
  expect(supabase.rpc).toHaveBeenCalledWith('get_audit_logs', { p_filters: {}, p_page: 1, p_page_size: 5 });
  expect(auditLogsSetter()).toHaveBeenCalledWith([
    expect.objectContaining({ action_type: 'CREATE', user_name: 'Alice', entity_name: 'Entity A' }),
  ]);
  expectLoadingCycle();
  expect(stateValues[1]).toBe(false);
  expect(stateValues[2]).toBe(null);
  expect(totalPagesSetter()).toHaveBeenCalledWith(1);
});

test('Mount: normalizes action_type and falls back user/entity names', async () => {
  (supabase.rpc as any).mockResolvedValue({
    data: [{ ...baseLog, id: 'log-2', action_type: 'delete', user_name: null, entity_name: null }],
    error: null,
    count: 1,
  });
  useAuditLogs();
  await effects.shift()!();
  await flush();
  expect(auditLogsSetter()).toHaveBeenCalledWith([
    expect.objectContaining({ action_type: 'DELETE', user_name: 'Unknown User', entity_name: 'No Entity' }),
  ]);
});

test('Mount (non-admin): does not fetch', async () => {
  mockProfile = { role: 'associate' };
  useAuditLogs();
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  await flush();
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Mount (head): fetches', async () => {
  mockProfile = { role: 'head' };
  useAuditLogs();
  await effects.shift()!();
  await flush();
  expect(supabase.rpc).toHaveBeenCalledWith('get_audit_logs', expect.anything());
});

test('Mount: RPC error sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  useAuditLogs();
  await effects.shift()!();
  await flush();

  expect(errorSetter()).toHaveBeenCalledWith('Fetch failed');
  expect(stateValues[2]).toBe('Fetch failed');
  expectLoadingCycle();
  expect(console.error).toHaveBeenCalled();
});

test('Mount: network rejection sets error', async () => {
  (supabase.rpc as any).mockRejectedValue(new Error('Network failure'));
  useAuditLogs();
  await effects.shift()!();
  await flush();

  expect(errorSetter()).toHaveBeenCalledWith('Network failure');
  expect(stateValues[2]).toBe('Network failure');
  expectLoadingCycle();
});

test('Total pages: derived from count', async () => {
  (supabase.rpc as any).mockResolvedValue({
    data: [baseLog, { ...baseLog, id: 'log-2' }],
    error: null,
    count: 12,
  });
  useAuditLogs({}, 5);
  await effects.shift()!();
  await flush();
  expect(totalPagesSetter()).toHaveBeenCalledWith(3);
});

test('Total pages: falls back to data length and minimum 1', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [], error: null });
  useAuditLogs();
  await effects.shift()!();
  await flush();
  expect(totalPagesSetter()).toHaveBeenCalledWith(1);
});

test('Log Audit Event: success rpc params and refresh', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'log_audit_event') return Promise.resolve({ data: 'log-id', error: null });
    if (fn === 'get_audit_logs') return Promise.resolve({ data: [baseLog], error: null, count: 1 });
    return Promise.resolve({ data: null, error: null });
  });
  const { logAuditEvent } = useAuditLogs();
  await logAuditEvent('CREATE', 'contacts', 'contact-1', { a: 1 }, { b: 2 });
  expect(supabase.rpc).toHaveBeenCalledWith('log_audit_event', {
    p_action: 'CREATE',
    p_table_name: 'contacts',
    p_record_id: 'contact-1',
    p_old_values: { a: 1 },
    p_new_values: { b: 2 },
    // p_metadata: {},
  });
  expect(supabase.rpc).toHaveBeenCalledWith('get_audit_logs', expect.anything());
});

test('Log Audit Event: throws on RPC error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'log failed' } });
  const { logAuditEvent } = useAuditLogs();
  await expect(logAuditEvent('DELETE', 'contacts', 'contact-1')).rejects.toThrow('log failed');
  expect(supabase.rpc).toHaveBeenCalledTimes(1);
  expect(supabase.rpc).not.toHaveBeenCalledWith('get_audit_logs', expect.anything());
});

test('Log Audit Event: rethrows network rejection', async () => {
  (supabase.rpc as any).mockRejectedValue(new Error('Network failure'));
  const { logAuditEvent } = useAuditLogs();
  await expect(logAuditEvent('CREATE', 'contacts')).rejects.toThrow('Network failure');
});

test('Clear Audit Logs: success returns count and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'admin_clear_audit_logs') return Promise.resolve({ data: 3, error: null });
    if (fn === 'get_audit_logs') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  const { clearAuditLogs } = useAuditLogs();
  const res = await clearAuditLogs({ actionType: 'CREATE' });
  expect(res).toBe(3);
  expect(supabase.rpc).toHaveBeenCalledWith('admin_clear_audit_logs', { p_filters: { actionType: 'CREATE' } });
  expect(supabase.rpc).toHaveBeenCalledWith('get_audit_logs', expect.anything());
  expect(stateValues[1]).toBe(false);
});

test('Clear Audit Logs: sets error, rethrows, loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'clear failed' } });
  const { clearAuditLogs } = useAuditLogs();
  await expect(clearAuditLogs({})).rejects.toThrow('clear failed');
  expect(errorSetter()).toHaveBeenCalledWith('clear failed');
  expect(stateValues[2]).toBe('clear failed');
  expect(stateValues[1]).toBe(false);
});

test('Summaries on empty logs', async () => {
  const { getActivitySummary, getTableActivity, getUserActivity } = useAuditLogs();
  expect(getActivitySummary()).toEqual({ totalActions: 0, creates: 0, updates: 0, deletes: 0, recentActivity: [] });
  expect(getTableActivity()).toEqual([]);
  expect(getUserActivity()).toEqual([]);
});

test('Page controls', async () => {
  const { goToPage, goToNextPage, goToPreviousPage } = useAuditLogs();
  goToPage(3); 
  expect(currentPageSetter()).toHaveBeenCalledWith(3);
  goToNextPage(); 
  expect(currentPageSetter()).toHaveBeenCalledWith(2);
  goToPreviousPage(); 
  expect(currentPageSetter()).toHaveBeenCalledWith(1);
});

test('Refetch calls get_audit_logs', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [baseLog], error: null });
  const { refetch } = useAuditLogs();
  await refetch();
  expect(supabase.rpc).toHaveBeenCalledWith('get_audit_logs', { p_filters: undefined , p_page: 1, p_page_size: 5 }); 
});