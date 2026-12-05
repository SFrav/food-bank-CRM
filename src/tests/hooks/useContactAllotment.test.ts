import { test, expect, vi, beforeEach } from 'vitest';
import { useContactAllotment } from '@/hooks/useContactAllotment';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  // useMemo: (fn: any, _d: any) => fn,
}));

const setQueryData = vi.fn();
const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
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
  getQueriesData.mockReturnValue([]);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const makeAllotment = (over: any = {}) => ({
  allotment_id: 'att1',
  division_id: 'div1',
  contact_id: 'contact1',
  referrer_id: 'ref1',
  referrer_org: 'org',
  referrer_code: 'rc',
  referrer_name: 'R',
  approver_org: 'org',
  approver_name: 'A',
  date: new Date().toISOString(),
  visit_num: 1,
  attended: false,
  serving: null,
  served: null,
  visit_type: 'referral',
  updated_at: new Date().toISOString(),
  ...over,
});

test('Allotments returned from RPC', () => {
  mockQuery.mockReturnValue({ data: [makeAllotment({ attended: false })], isLoading: false, error: null, refetch: vi.fn() });
  const { allotment } = useContactAllotment('contact1');
  expect(allotment).toHaveLength(1);
  expect(allotment[0]).toMatchObject({ allotment_id: 'att1' });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['contacts', 'allotment', 'contact1'], enabled: true }));
});

test('Query disabled without contact ID', () => {
  useContactAllotment(undefined);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ enabled: false }));
});

test('Mark Attendance: toggles optimistically', async () => {
  const { markAttendance } = useContactAllotment('contact1');
  const res = await markAttendance('att1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_allotment_attendance', { p_id: 'att1' });
  const [key, updater] = setQueriesData.mock.calls[0];
  expect(key).toEqual({ queryKey: ['contacts', 'allotment'] });
  expect(updater([makeAllotment({ attended: false })])[0]).toMatchObject({ attended: true });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts', 'allotment'] });
});

test('Mark Attendance: rollback on error', async () => {
  const stale = makeAllotment({ attended: false });
  getQueriesData.mockReturnValue([[['contacts', 'allotment', 'contact1'], [stale]]]);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markAttendance } = useContactAllotment('contact1');
  const res = await markAttendance('att1');
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'allotment', 'contact1'], [stale]);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

test('Mark Attendance: violation mapping', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(Object.assign(new Error('uq_contacts_allotment'), { code: '23505' }));
  const { markAttendance } = useContactAllotment('contact1');
  const res = await markAttendance('att1');
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Error',
    description: 'An allotment for this beneficiary on this date already exists',
    variant: 'destructive',
  });
});

test('Mark Serving: toggles optimistically', async () => {
  const { markAllotmentServing } = useContactAllotment('contact1');
  const res = await markAllotmentServing('att1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_allotment_serving', { p_id: 'att1' });
  const [, updater] = setQueriesData.mock.calls[0];
  expect(updater([makeAllotment({ serving: false })])[0]).toMatchObject({ serving: true });
});

test('Mark Served: marks served optimistically', async () => {
  const { markServed } = useContactAllotment('contact1');
  const res = await markServed('att1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_allotment_served', { p_id: 'att1' });
  const [, updater] = setQueriesData.mock.calls[0];
  expect(updater([makeAllotment({ served: false })])[0]).toMatchObject({ served: true });
});

test('Mark Served: rollback on error', async () => {
  const stale = makeAllotment({ served: false });
  getQueriesData.mockReturnValue([[['contacts', 'allotment', 'contact1'], [stale]]]);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markServed } = useContactAllotment('contact1');
  const res = await markServed('att1');
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['contacts', 'allotment', 'contact1'], [stale]);
});

test('Insert Discretionary: defaults type to drop_in and invalidates family', async () => {
  const { insertDiscretionary } = useContactAllotment('contact1');
  const res = await insertDiscretionary({ type: '', note: 'n1', userId: 'u1' });
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('insert_allotment_discretionary', expect.objectContaining({
    p_contact_id: 'contact1',
    p_user_id: 'u1',
    p_type: 'drop_in',
    p_date: expect.any(String),
    p_note: 'n1',
  }));
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['contacts', 'allotment'] });
});

test('Insert Discretionary: error toast', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { insertDiscretionary } = useContactAllotment('contact1');
  const res = await insertDiscretionary({ type: 'referral', note: 'n1', userId: 'u1' });
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Error',
    description: expect.any(String),
    variant: 'destructive',
  });
});

test('Loading reflects query state', () => {
  mockQuery.mockReturnValue({ data: [], isLoading: true, error: null, refetch: vi.fn() });
  const { loading } = useContactAllotment('contact1');
  expect(loading).toBe(true);
});