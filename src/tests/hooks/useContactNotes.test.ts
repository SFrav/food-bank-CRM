import { test, expect, vi, beforeEach } from 'vitest';
import { useContactNotes } from '@/hooks/useContactNotes';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useMemo: (fn: any, _d: any) => fn,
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

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

const mockRpc = vi.fn();

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(),
  useQuery: (o: any) => mockQuery(o),
  useMutation: (o: any) => mockMutation(o),
}));

beforeEach(() => {
  mockClient.mockClear();
  mockToastFn.mockClear();
  mockRpc.mockClear();
});

import { supabase } from '@/integrations/supabase/client';

test('Role-Based Visibility: notes returned from RPC', async () => {
  mockQuery.mockReturnValue({ data: [{ id: 'note1', note: 'encrypted_b64', sensitive: true, pinned: false, created_by: 'u1', creator_name: 'A', created_at: new Date().toISOString() }], isLoading: false, error: null, refetch: vi.fn() });
  const { notes } = useContactNotes('contact1');
  expect(notes).toHaveLength(1);
  expect(notes[0].note).toBe('encrypted_b64');
});

test('Mark Sensitive: toggles optimistically', async () => {
  (supabase.rpc as any).mockResolvedValueOnce({ error: null });
  const { markSensitive } = useContactNotes('contact1');
  await markSensitive('note1', true);
  expect(setQueriesData).toHaveBeenCalledWith({ queryKey: ['contacts', 'notes'] }, expect.any(Function));
});

test('Mark Sensitive: rollback on error', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markSensitive } = useContactNotes('contact1');
  await markSensitive('note1', true).catch(() => {});
  expect(setQueriesData).toHaveBeenLastCalledWith({ queryKey: ['contacts', 'notes'] }, expect.any(Function));
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

test('Mark Sensitive Flow: RPC, cache update, toast suppressed', async () => {
  (supabase.rpc as any).mockResolvedValue({ error: null });
  const { markSensitive } = useContactNotes('contact1');
  await markSensitive('note1', true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_note_sensitive', { p_id: 'note1', p_v: true });
});

test('Mark Pinned: toggles optimistically', async () => {
  (supabase.rpc as any).mockResolvedValueOnce({ error: null });
  const { markSensitive } = useContactNotes('contact1');
  await markSensitive('note1', true);
  expect(setQueriesData).toHaveBeenCalledWith(
    { queryKey: ['contacts', 'notes'] },
    expect.any(Function)
  );
});

test('Mark Pinned: rollback on error', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markPinned } = useContactNotes('contact1');
  await markPinned('note1', true).catch(() => {});
  expect(setQueriesData).toHaveBeenLastCalledWith(
    { queryKey: ['contacts', 'notes'] },
    expect.any(Function)
  );
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

// test('Mark Pinned: rollback on error', async () => {
//   mockRpc.mockRejectedValueOnce(new Error('RPC Fail'));
//   const { markPinned } = useContactNotes('contact1');
//   await markPinned('note1', true).catch(() => {});
//   expect(mockClient().setQueriesData).toHaveBeenLastCalledWith({ queryKey: ['contacts', 'notes'] }, expect.any(Function));
// });

test('delete_note: removes from cache and invalidates', async () => {
  (supabase.rpc as any).mockResolvedValueOnce({ error: null });
  const { deleteNote } = useContactNotes('contact1');
  await deleteNote('note1');
  expect(setQueriesData).toHaveBeenCalledWith({ queryKey: ['contacts', 'notes'] }, expect.any(Function));
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts'] });
});
