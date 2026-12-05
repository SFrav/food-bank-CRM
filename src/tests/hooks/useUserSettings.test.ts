import { test, expect, vi, beforeEach } from 'vitest';
import { useUserSettings } from '@/hooks/useUserSettings';

const stateSetters: any[] = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  // useMemo: (fn: any, _d: any) => fn,
  useState: (init: any) => {
      const idx = stateSetters.length;
      stateSetters[idx] = vi.fn();
      return [init, stateSetters[idx]];
    },
  useEffect: vi.fn(),
}));

let mockUser: { id: string } | null = { id: 'user1' };
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData });

const mockMutation = vi.fn((o: any) => {
  const mutateAsync = vi.fn(async (v: any) => {
    let context: any;
    try {
      if (o.onMutate) context = await o.onMutate(v);
      await o.mutationFn?.(v);
      if (o.onSettled) await o.onSettled();
      return { success: true };
    } catch (e: any) {
      if (o.onError) o.onError(e, v, context);
      throw e;
    }
  });
  return { mutate: mutateAsync, mutateAsync, isMutating: false, isError: false, error: null };
});
const mockQuery = vi.fn().mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });

vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

vi.mock('@tanstack/react-query', () => ({
  queryOptions: (o: any) => o,
  useQueryClient: () => mockClient(),
  useQuery: (o: any) => mockQuery(o),
  useMutation: (o: any) => mockMutation(o),
}));

beforeEach(() => {
  vi.clearAllMocks();
  mockUser = { id: 'user1' }
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });
  getQueriesData.mockReturnValue([]);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const settingUpdate = (over: any = {}) => ({ key: 'dark_mode', value: 'true', ...over });


test('Updated data returned from RPC', () => {
  mockQuery.mockReturnValue({ data: [settingUpdate({ sensitive: true })], isLoading: false, error: null, refetch: vi.fn() });
  const { settings } = useUserSettings();
  expect(settings).toHaveLength(1);
  expect(settings[0]).toMatchObject({ key: 'dark_mode', value: 'true' });
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['user_settings', 'user1'], enabled: true }));
});

test('Loading reflects query state', () => {
  mockQuery.mockReturnValue({ data: [], isLoading: true, error: null, refetch: vi.fn() });
  const { loading } = useUserSettings();
  expect(loading).toBe(true);
});