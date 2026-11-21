import { test, expect, beforeEach, vi } from 'vitest';

const stateSetters: any[] = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useMemo: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn(),
}));

const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData });

const mockMutation = vi.fn((o: any) => {
  const mutateAsync = vi.fn(async (v: any) => {
    let snaps: any = [];
    try {
      if (o.onMutate) { const r: any = await o.onMutate(v); snaps = r?.snapshots ?? []; }
      await o.mutationFn?.(v);
      if (o.onSettled) await o.onSettled();
      return { success: true };
    } catch (e: any) { if (o.onError) o.onError(e, v, { snapshots: snaps }); throw e; }
  });
  return { mutate: mutateAsync, mutateAsync, isMutating: false, isError: false, error: null };
});
const mockQuery = vi.fn().mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(),
  useQuery: (o: any) => mockQuery(o),
  useMutation: (o: any) => mockMutation(o),
}));

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

import { supabase } from '@/integrations/supabase/client';
import { useContacts } from '@/hooks/useContacts';

beforeEach(() => {
  stateSetters.length = 0;
  mockClient.mockClear();
  mockToastFn.mockClear();
  (supabase.rpc as any).mockClear();
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });
});

test('Create Contact: RPC calls', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_contact') {
      return { single: () => Promise.resolve({ data: 'c1', error: null }) };
    }
    return Promise.resolve({ error: null });
  });
  const { createContact } = useContacts();
  await createContact({ name: 'Test', email: 'test@test.com', status: 'inactive' } as any, true);
  expect(supabase.rpc).toHaveBeenCalledWith('create_contact', expect.objectContaining({ p_name: 'Test', p_sensitive: true, p_pinned: false }));
});

test('Update Contact: RPC calls and patch', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_contact') {
      return { single: () => Promise.resolve({ data: 'updated', error: null }) };
    }
    return Promise.resolve({ error: null });
  });
  getQueriesData.mockReturnValue([['contacts', []]] as any);
  const { updateContact } = useContacts();
  const res = await updateContact({ id: 'c1', name: 'Test', email: 'test@test.com', status: 'inactive', user_id: 'u1' } as any, true, true);
  expect(supabase.rpc).toHaveBeenCalledWith('update_contact', expect.objectContaining({ p_id: 'c1', p_sensitive: true, p_pinned: true }));
  expect(res.success).toBe(true);
  expect(setQueriesData).toHaveBeenCalledWith({ queryKey: ['contacts', 'list'] }, expect.any(Function));
});

test('Refetch: toggles filterQueue', async () => {
  const { refetch } = useContacts();
  await refetch(true);
  expect(stateSetters[0]).toHaveBeenCalledWith(true);
});

test('Check Duplicates: sets isExactMatch true', async () => {
  (supabase.rpc as any).mockImplementation((fn: string, args?: any) => {
    if (fn === 'get_contact_duplicates') {
      if (args?.p_exact) return Promise.resolve({ data: [{ id: 'd1', name: 'Test', email: null, gender: null, age_bracket: null, phone: null, street_address: null, postcode: null, region_id: null, status: 'inactive', delayed_days: 0, notes: null, user_id: 'u1' }], error: null });
      return Promise.resolve({ data: [], error: null });
    }
    return Promise.resolve({ error: null });
  });
  const { checkDuplicates, isExactMatch } = useContacts();
  const dups = await checkDuplicates({ name: 'Test', email: 'test@test.com' });
  expect(dups.length).toBe(1);
  expect(stateSetters[1]).toHaveBeenCalledWith(true);
  expect(isExactMatch).toBe(false);
});

test('Check Duplicates: sets isExactMatch false when no exact', async () => {
  (supabase.rpc as any).mockImplementation((fn: string, args?: any) => {
    if (fn === 'get_contact_duplicates') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ error: null });
  });
  const { checkDuplicates } = useContacts();
  await checkDuplicates({ name: 'Test' });
  expect(stateSetters[1]).toHaveBeenCalledWith(false);
});

test('Merge Contacts: RPC calls', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'merge_contacts') return Promise.resolve({ error: null });
    return Promise.resolve({ error: null });
  });
  invalidateQueries.mockClear();
  const { mergeContacts } = useContacts();
  const res = await mergeContacts('p1', 's1');
  expect(supabase.rpc).toHaveBeenCalledWith('merge_contacts', expect.objectContaining({ p_primary: 'p1', p_secondary: 's1' }));
  expect(res.success).toBe(true);
});