import { test, expect, beforeEach, vi } from 'vitest';

const stateSetters: any[] = [];
const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData });

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn(),
}));

const refetchMock = vi.fn();

const mockMutation = vi.fn((o: any) => {
    const mutateAsync = vi.fn(async (v: any) => {
      let snaps: any = [];
      try {
        if (o.onMutate) { const r: any = await o.onMutate(v); snaps = r?.snapshots ?? []; }
        await o.mutationFn?.(v);
        if (o.onSettled) await o.onSettled();
        return { success: true };
      } catch (e: any) {
        if (o.onError) o.onError(e, v, { snapshots: snaps });
        throw e;
      }
    });
    return {
      mutate: mutateAsync,
      mutateAsync: mutateAsync,
      isMutating: false, isError: false, error: null, isPending: false,
    };
});

const mockQuery = vi.fn().mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(), //() => ({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData }),
  useQuery: (o: any) => mockQuery(o), //(_o: any) => ({ data: [], isLoading: false, error: null, refetch: refetchMock }),
  useMutation: (o: any) => mockMutation(o),
}));

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

import { supabase } from '@/integrations/supabase/client';
import { useContacts } from '@/hooks/useContacts';

beforeEach(() => {
  stateSetters.length = 0;
  setQueriesData.mockClear();
  getQueriesData.mockReset().mockReturnValue([]);
  cancelQueries.mockClear();
  invalidateQueries.mockClear();
  setQueryData.mockClear();
  refetchMock.mockClear();
  mockToastFn.mockClear();
  (supabase.rpc as any).mockClear();
});

test('Create Contact: RPC call', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_contact') return { single: () => Promise.resolve({ data: 'c1', error: null }) };
    return Promise.resolve({ error: null });
  });
  const { createContact } = useContacts();
  const res = await createContact({ name: 'Test', email: 'test@test.com', status: 'inactive' } as any, true);
  expect(res).toBeDefined();
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('create_contact', expect.objectContaining({ p_name: 'Test', p_sensitive: true, p_pinned: false }));
});

test('Create Contact: validation failure returns a result and toasts', async () => {
  const { createContact } = useContacts();
  const res = await createContact({ name: '', email: 'not-an-email', status: 'inactive' } as any, false);
  expect(res).toBeDefined();
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Validation Error', variant: 'destructive', description: expect.stringContaining('Name is required') });
});

test('Create Contact: RPC error returns failure', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_contact') return { single: () => Promise.resolve({ data: null, error: { message: 'boom', code: 'P0001' } }) };
    return Promise.resolve({ error: null });
  });
  const { createContact } = useContacts();
  const res = await createContact({ name: 'Test', email: 'test@test.com', status: 'inactive' } as any, false);
  expect(res).toBeDefined();
  expect(res.success).toBe(false);
});

test('Update Contact: RPC call and patch', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_contact') return { single: () => Promise.resolve({ data: 'updated', error: null }) };
    return Promise.resolve({ error: null });
  });
  getQueriesData.mockReturnValue([['contacts', []]] as any);
  const { updateContact } = useContacts();
  const res = await updateContact({ id: 'c1', name: 'Test', email: 'test@test.com', status: 'inactive', user_id: 'u1' } as any, true, true);
  expect(supabase.rpc).toHaveBeenCalledWith('update_contact', expect.objectContaining({ p_id: 'c1', p_sensitive: true, p_pinned: true }));
  expect(res.success).toBe(true);
  expect(setQueriesData).toHaveBeenCalledWith({ queryKey: ['contacts', 'list'] }, expect.any(Function));
});

test('Update Contact: rollback on error', async () => {
  (supabase.rpc as any).mockImplementation(() => ({ single: () => Promise.resolve({ data: null, error: { message: 'boom', code: 'P0001' } }) }));
  const rows = [{ id: 'c1', name: 'Original' }];
  getQueriesData.mockReturnValue([[['contacts', 'list'], rows]]);
  const { updateContact } = useContacts();
  const res = await updateContact({ id: 'c1', name: 'New', email: 'x', status: 'inactive', user_id: 'u1' } as any, true, false);
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'list'], rows);
});

test('Update Contact: optimistic patch spreads contact fields only (not vars meta)', async () => {
  (supabase.rpc as any).mockImplementation(() => ({ single: () => Promise.resolve({ data: 'ok', error: null }) }));
  getQueriesData.mockReturnValue([['contacts', [{ id: 'c1', name: 'Old' }]]]);
  const { updateContact } = useContacts();
  await updateContact({ id: 'c1', name: 'New', email: 'e', status: 'inactive', user_id: 'u1' } as any, true, false);
  const patchFn = setQueriesData.mock.calls[0][1];
  const patched = patchFn([{ id: 'c1', name: 'Old' }]);
  expect(patched).toHaveLength(1);
  expect(patched[0].name).toBe('New');
  expect(patched[0]).not.toHaveProperty('sensitive');
  expect(patched[0]).not.toHaveProperty('pinned');
  expect(patched[0]).not.toHaveProperty('c');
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
  const { checkDuplicates } = useContacts();
  const dups = await checkDuplicates({ name: 'Test', email: 'test@test.com' });
  expect(dups.length).toBe(1);
  expect(stateSetters[1]).toHaveBeenCalledWith(true);
});

test('Check Duplicates: sets isExactMatch false when no exact', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'get_contact_duplicates') return Promise.resolve({ data: [], error: null });
    return Promise.resolve({ error: null });
  });
  const { checkDuplicates } = useContacts();
  await checkDuplicates({ name: 'Test' });
  expect(stateSetters[1]).toHaveBeenCalledWith(false);
});

test('Check Duplicates: exact empty falls back to non-exact, sliced to 4', async () => {
  (supabase.rpc as any).mockImplementation((fn: string, args?: any) => {
    if (fn === 'get_contact_duplicates') {
      if (args?.p_exact) return Promise.resolve({ data: [], error: null });
      return Promise.resolve({ data: Array.from({ length: 6 }, (_, i) => ({ id: `d${i}`, name: 'T', email: null, gender: null, age_bracket: null, phone: null, street_address: null, postcode: null, region_id: null, status: 'inactive', delayed_days: 0, notes: null, user_id: 'u1' })), error: null });
    }
    return Promise.resolve({ error: null });
  });
  const { checkDuplicates } = useContacts();
  const dups = await checkDuplicates({ name: 'T' });
  expect(dups.length).toBe(4);
  expect(stateSetters[1]).toHaveBeenCalledWith(false);
});

test('Merge Contacts: RPC call', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'merge_contacts') return Promise.resolve({ error: null });
    return Promise.resolve({ error: null });
  });
  const { mergeContacts } = useContacts();
  const res = await mergeContacts('p1', 's1');
  expect(supabase.rpc).toHaveBeenCalledWith('merge_contacts', expect.objectContaining({ p_primary: 'p1', p_secondary: 's1' }));
  expect(res.success).toBe(true);
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts'] });
});

test('Delete Contact: RPC, optimistic filter patch, invalidation', async () => {
  (supabase.rpc as any).mockImplementation(() => Promise.resolve({ error: null }));
  getQueriesData.mockReturnValue([['contacts', [{ id: 'c1', name: 'A' }, { id: 'c2', name: 'B' }]]]);
  const { deleteContact } = useContacts();
  const res = await deleteContact('c1');
  expect(supabase.rpc).toHaveBeenCalledWith('delete_contact', { p_id: 'c1' });
  expect(res.success).toBe(true);
  expect(setQueriesData).toHaveBeenCalledWith({ queryKey: ['contacts', 'list'] }, expect.any(Function));
  const patchFn = setQueriesData.mock.calls[0][1];
  expect(patchFn([{ id: 'c1', name: 'A' }, { id: 'c2', name: 'B' }])).toEqual([{ id: 'c2', name: 'B' }]);
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts'] });
});

test('Update Contact: violation mapped result', async () => {
  (supabase.rpc as any).mockImplementation(() => ({ single: () => Promise.resolve({ data: null, error: { message: 'contacts_email_key', code: '23505' } }) }));
  getQueriesData.mockReturnValue([['contacts', []]]);
  const { updateContact } = useContacts();
  const res = await updateContact({ id: 'c1', name: 'x', status: 'inactive', user_id: 'u1' } as any, false, false);
  expect(res.success).toBe(false);
  expect(res.error).toBe('A contact with this email address already exists');
});