import { test, expect, vi, beforeEach } from 'vitest';
import { useContactNotes } from '@/hooks/useContactNotes';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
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

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(),
  useQuery: (o: any) => mockQuery(o),
  useMutation: (o: any) => mockMutation(o),
}));

beforeEach(() => {
  vi.clearAllMocks();
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });
  getQueriesData.mockReturnValue([]);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const makeNote = (over: any = {}) => ({ id: 'note1', note: 'encrypted_b64', sensitive: false, pinned: false, created_by: 'u1', creator_name: 'A', created_at: new Date().toISOString(), ...over });

test('Role-Based Visibility: notes returned from RPC', () => {
  mockQuery.mockReturnValue({ data: [makeNote({ sensitive: true })], isLoading: false, error: null, refetch: vi.fn() });
  const { notes } = useContactNotes('contact1');
  expect(notes).toHaveLength(1);
  expect(notes[0]).toMatchObject({ id: 'note1', note: 'encrypted_b64' });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['contacts', 'notes', 'contact1'], enabled: true }));
});

test('Query disabled without contact ID', () => {
  useContactNotes(null);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ enabled: false }));
});

test('Mark Sensitive: toggles optimistically', async () => {
  const { markSensitive } = useContactNotes('contact1');
  const res = await markSensitive('note1', true);
  expect(res.success).toBe(true);
  const [key, updater] = setQueriesData.mock.calls[0];
  expect(key).toEqual({ queryKey: ['contacts', 'notes'] });
  expect(updater([makeNote({ sensitive: false })])[0]).toMatchObject({ sensitive: true });
});

test('Mark Sensitive: rollback on error', async () => {
  const stale = makeNote({ sensitive: false });
  getQueriesData.mockReturnValue([[['contacts', 'notes', 'contact1'], [stale]]]);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markSensitive } = useContactNotes('contact1');
  const res = await markSensitive('note1', true);
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'notes', 'contact1'], [stale]);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

test('Mark Sensitive Flow: RPC, cache update, toast suppressed', async () => {
  const { markSensitive } = useContactNotes('contact1');
  await markSensitive('note1', true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_note_sensitive', { p_id: 'note1', p_v: true });
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Mark Pinned: toggles optimistically', async () => {
  const { markPinned } = useContactNotes('contact1');
  const res = await markPinned('note1', true);
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_note_pinned', { p_id: 'note1', p_v: true });
  const [, updater] = setQueriesData.mock.calls[0];
  expect(updater([makeNote({ pinned: false })])[0]).toMatchObject({ pinned: true });
});

test('Mark Pinned: rollback on error', async () => {
  const stale = makeNote({ pinned: false });
  getQueriesData.mockReturnValue([[['contacts', 'notes', 'contact1'], [stale]]]);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markPinned } = useContactNotes('contact1');
  const res = await markPinned('note1', true);
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'notes', 'contact1'], [stale]);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

test('delete_note: optimistic removal and family invalidation', async () => {
  const oldNotes = [makeNote({ id: 'note1' }), makeNote({ id: 'note2', note: 'b' })];
  getQueriesData.mockReturnValue([[['contacts', 'notes', 'contact1'], oldNotes]]);
  const { deleteNote } = useContactNotes('contact1');
  const res = await deleteNote('note1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('delete_contact_note', { p_note_id: 'note1' });
  const [, updater] = setQueriesData.mock.calls[0];
  expect(updater(oldNotes)).toEqual([oldNotes[1]]);
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts', 'notes'] });
});

test('Loading reflects query state', () => {
  mockQuery.mockReturnValue({ data: [], isLoading: true, error: null, refetch: vi.fn() });
  const { loading } = useContactNotes('contact1');
  expect(loading).toBe(true);
});