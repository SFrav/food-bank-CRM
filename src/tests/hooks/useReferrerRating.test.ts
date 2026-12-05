import { test, expect, vi, beforeEach } from 'vitest';
import { supabase } from '@/integrations/supabase/client';
import { useReferrerRating } from '@/hooks/useReferrerRating';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
}));

const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData });

let mockProfile: any = { region_id: 'region1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));

const mockMutation = vi.fn((o: any) => {
  const mutateAsync = vi.fn(async (v: any) => {
    try {
      await o.mutationFn?.(v);
      if (o.onSettled) await o.onSettled();
      return { success: true };
    } catch (e: any) {
      if (o.onError) o.onError(e, v, undefined);
      throw e;
    }
  });
  return { mutate: mutateAsync, mutateAsync, isPending: false, isError: false, error: null };
});

let averageQueryResult: any;
let ratingsQueryResult: any;
const mockQuery = vi.fn((o: any) => {
  if (o.queryKey?.[0] === 'referrerRatingsAverage') return averageQueryResult;
  return ratingsQueryResult;
});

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
  // vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { region_id: 'region1' };
  averageQueryResult = { data: [], isLoading: false, error: null, refetch: vi.fn() };
  ratingsQueryResult = { data: [], isLoading: false, error: null, refetch: vi.fn() };
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

const makeAverage = (over: any = {}) => ({
  referrer_id: 'r1',
  entity_name: 'Entity',
  referrer_name: 'Referrer A',
  rate_screening: 4,
  rate_support: 3,
  rate_inform: 2,
  rate_enumeration: 1,
  last_rating: '2027-01-01T00:00:00Z',
  ...over,
});

const makeRating = (over: any = {}) => ({
  id: 'rating1',
  referrer_id: 'r1',
  is_referrer: true,
  contact_id: 'c1',
  rater_id: 'u1',
  rate_screening: 4,
  rate_support: 3,
  rate_inform: 2,
  rate_enumeration: 1,
  note: 'n',
  created_at: '2027-01-01T00:00:00Z',
  updated_at: '2027-01-01T00:00:00Z',
  ...over,
});

const makeCreateParams = () => ({ referrer: 'r1', contact: 'c1', rating_screen: 4, rating_support: 3, rating_inform: 2, rating_enumeration: 1, notes: 'n', created_by: 'u1' });

const makeUpdateParams = () => ({ id: 'rating1', referrer: 'r1', contact: 'c1', rating_screen: 5, rating_support: 4, rating_inform: 3, rating_enumeration: 2, notes: 'n2', updated_by: 'u1' });

test('Average queries: returned from RPC-backed query', () => {
  averageQueryResult = { data: [makeAverage()], isLoading: false, error: null, refetch: vi.fn() };
  const { averageRatings } = useReferrerRating('r1');
  expect(averageRatings).toHaveLength(1);
  expect(averageRatings[0]).toMatchObject({ referrer_id: 'r1', entity_name: 'Entity' });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['referrerRatingsAverage', 'region1'] }));
});

test('Ratings query: enabled true when referrer id provided', () => {
  ratingsQueryResult = { data: [makeRating()], isLoading: false, error: null, refetch: vi.fn() };
  const { ratings } = useReferrerRating('r1');
  expect(ratings).toHaveLength(1);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['referrerRating', 'r1'], enabled: true }));
});

test('Ratings query: disabled without referrer id', () => {
  useReferrerRating(undefined);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['referrerRating'], enabled: false }));
});

test('Average query: fires without profile region (current unguarded behavior)', () => {
  mockProfile = undefined;
  useReferrerRating('r1');
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['referrerRatingsAverage'] }));
});

test('Create Rating success: RPC params mapped & onSettled invalidates rating/average', async () => {
  const { createRating } = useReferrerRating('r1');
  const res = await createRating(makeCreateParams());
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('create_referrer_rating', {
    p_referrer_id: 'r1', p_contact_id: 'c1',
    p_rate_screening: 4, p_rate_support: 3, p_rate_inform: 2, p_rate_enumeration: 1,
    p_note: 'n', p_created_by: 'u1',
  });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRating', 'r1'] });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRatingsAverage', 'region1'] });
});

test('Create Rating error: mapped ViolationMessages toast & failure result', async () => {
  (supabase.rpc as any).mockRejectedValueOnce({ message: 'uq_referrer_rating', code: '23505' });
  const { createRating } = useReferrerRating('r1');
  const res = await createRating(makeCreateParams());
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Rating for this referrer and contact already exists', variant: 'destructive' });
});

test('Update Rating success: RPC params mapped & onSettled invalidates', async () => {
  const { updateRating } = useReferrerRating('r1');
  const res = await updateRating(makeUpdateParams());
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('update_referrer_rating', {
    p_id: 'rating1', p_referrer_id: 'r1', p_contact_id: 'c1',
    p_rate_screening: 5, p_rate_support: 4, p_rate_inform: 3, p_rate_enumeration: 2,
    p_note: 'n2', p_updated_by: 'u1',
  });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRating', 'r1'] });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRatingsAverage', 'region1'] });
});

test('Update Rating error: destructive toast & failure result', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { updateRating } = useReferrerRating('r1');
  const res = await updateRating(makeUpdateParams());
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
});

test('Delete Rating success: RPC params & onSettled invalidates', async () => {
  const { deleteRating } = useReferrerRating('r1');
  const res = await deleteRating('rating1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('delete_referrer_rating', { p_id: 'rating1' });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRating', 'r1'] });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRatingsAverage', 'region1'] });
});

test('Delete Rating error: destructive toast & failure result', async () => {
  const spy = vi.spyOn(console, 'log').mockImplementation(() => {});
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { deleteRating } = useReferrerRating('r1');
  const res = await deleteRating('rating1');
  expect(res.success).toBe(false);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: expect.any(String), variant: 'destructive' });
  spy.mockRestore();
});

test('Create invalidates bare average key when profile missing', async () => {
  mockProfile = undefined;
  const { createRating } = useReferrerRating('r1');
  await createRating(makeCreateParams());
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['referrerRatingsAverage'] });
});

test('Loading combines query loading state', () => {
  averageQueryResult = { data: [], isLoading: true, error: null, refetch: vi.fn() };
  const { loading } = useReferrerRating('r1');
  expect(loading).toBe(true);
});

test('Error and refetch functions pass through from queries', () => {
  const avgRefetch = vi.fn(), ratingsRefetch = vi.fn();
  averageQueryResult = { data: [], isLoading: false, error: new Error('avg fail'), refetch: avgRefetch };
  ratingsQueryResult = { data: [], isLoading: false, error: new Error('ratings fail'), refetch: ratingsRefetch };
  const { error, refetchAverage, refetchRatings } = useReferrerRating('r1');
  expect(error).toBeInstanceOf(Error);
  expect(refetchAverage).toBe(avgRefetch);
  expect(refetchRatings).toBe(ratingsRefetch);
});