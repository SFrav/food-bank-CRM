import { test, expect, vi, beforeEach } from 'vitest';
import { useContactDays } from '@/hooks/useContactDays';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  // useMemo: (fn: any, _d: any) => fn,
}));

const setQueryData = vi.fn();
const getQueryData = vi.fn().mockReturnValue(undefined);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueryData, getQueryData, cancelQueries, invalidateQueries });

const mockMutation = vi.fn((o: any) => {
  const mutateAsync = vi.fn(async (v: any) => {
    let ctx: any = {};
    try {
      if (o.onMutate) ctx = (await o.onMutate(v)) ?? {};
      await o.mutationFn?.(v);
      if (o.onSettled) await o.onSettled();
      return { success: true };
    } catch (e: any) { if (o.onError) o.onError(e, v, ctx); throw e; }
  });
  return { mutate: mutateAsync, mutateAsync, isPending: false, isMutating: false, isError: false, error: null };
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
  getQueryData.mockReturnValue(undefined);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const makeDay = (over: any = {}) => ({ contact_id: 'contact1', day_of_week: 1, is_available: true, ...over });

test('Contact days returned from RPC', () => {
  mockQuery.mockReturnValue({ data: [makeDay({ day_of_week: 1 })], isLoading: false, error: null, refetch: vi.fn() });
  const { contactDays } = useContactDays('contact1');
  expect(contactDays).toHaveLength(1);
  expect(contactDays[0]).toMatchObject({ day_of_week: 1, is_available: true });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['contacts', 'days', 'contact1'], enabled: true }));
});

test('Query disabled without contact ID', () => {
  useContactDays(undefined);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ enabled: false }));
});

test('Upsert: toggles optimistically', async () => {
  const { upsertContactDays } = useContactDays('contact1');
  const res = await upsertContactDays(2, true);
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('upsert_contact_days', {
    p_contact_id: 'contact1',
    p_day_of_week: 2,
    p_available: true,
  });
  const [key, updater] = setQueryData.mock.calls[0];
  expect(key).toEqual(['contacts', 'days', 'contact1']);
  expect(updater([makeDay({ day_of_week: 2, is_available: false })])[0]).toMatchObject({ is_available: true });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts', 'days', 'contact1'] });
});

test('Upsert: rollback on error & violation mapped toast', async () => {
  const stale = makeDay({ day_of_week: 2, is_available: true });
  getQueryData.mockReturnValue([stale]);
  (supabase.rpc as any).mockRejectedValueOnce(Object.assign(new Error('uq_contacts_days'), { code: '23505' }));
  const { upsertContactDays } = useContactDays('contact1');
  const res = await upsertContactDays(2, true);
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'days', 'contact1'], [stale]);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Error',
    description: 'Availability day already set for this contact',
    variant: 'destructive',
  });
});

test('Upsert: throws when contactId undefined, RPC not called', async () => {
  const { upsertContactDays } = useContactDays(undefined);
  const res = await upsertContactDays(1, true);
  expect(res.success).toBe(false);
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Delete: no optimistic patch, RPC + invalidate', async () => {
  const { deleteContactDays } = useContactDays('contact1');
  const res = await deleteContactDays();
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('delete_contact_days', { p_contact_id: 'contact1' });
  expect(setQueryData).not.toHaveBeenCalled();
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts', 'days', 'contact1'] });
});

test('Delete: error toasts', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { deleteContactDays } = useContactDays('contact1');
  const res = await deleteContactDays();
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Error',
    description: expect.any(String),
    variant: 'destructive',
  });
});

test('Refetch', async () => {
  const refetchSpy = vi.fn().mockResolvedValue(undefined);
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: refetchSpy });
  const { refetch } = useContactDays('contact1');
  await refetch();
  expect(refetchSpy).toHaveBeenCalled();
});

// test('Error Text: violation mapping surfaced through Result', async () => {
//   (supabase.rpc as any).mockImplementation(() => ({ single: () => Promise.resolve({ data: null, error: { message: 'uq_contacts_days', code: '23505' } }) }));
//   mockQuery.mockReturnValue([[['contacts', 'days', 'contact1'], []]]);
//   const { upsertContactDays } = useContactDays('contact1');
//   const res = await upsertContactDays({ daySelected: 0, isAvailable: true } as any, false);
//   expect(res.success).toBe(false);
//   expect(res.error).toBe('Availability day already set for this contact');
// });