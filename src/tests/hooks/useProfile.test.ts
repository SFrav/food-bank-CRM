import { test, expect, vi, beforeEach } from 'vitest';
import { useProfile } from '@/hooks/useProfile';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  // useMemo: (fn: any, _d: any) => fn,
}));

let mockUser: { id: string } | null = { id: 'user1' };
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData });

const mockQuery = vi.fn().mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });

vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(),
  useQuery: (o: any) => mockQuery(o),
}));

beforeEach(() => {
  vi.clearAllMocks();
  mockUser = { id: 'user1' };
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });
  getQueriesData.mockReturnValue([]);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const profileUpdate = (over: any = {}) => ({ user_id: 'user1', full_name: 'Full Name', phone: '07111111111', ...over });


test('Updated data returned from RPC', () => {
  mockQuery.mockReturnValue({ data: [profileUpdate({ sensitive: true })], isLoading: false, error: null, refetch: vi.fn() });
  const { profile } = useProfile();
  expect(profile).toHaveLength(1);
  expect(profile[0]).toMatchObject({ user_id: 'user1', full_name: 'Full Name' });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['profile', 'user1'], enabled: true }));
});

test('Loading reflects query state', () => {
  mockQuery.mockReturnValue({ data: [], isLoading: true, error: null, refetch: vi.fn() });
  const { loading } = useProfile();
  expect(loading).toBe(true);
});