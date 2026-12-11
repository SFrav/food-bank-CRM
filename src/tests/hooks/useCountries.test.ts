import { test, expect, vi, beforeEach } from 'vitest';
import { useCountries } from '@/hooks/useCountries';

const stateSetters: any[] = [];
const effects: Array<() => void> = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn((fn) => { effects.push(fn); }),
}));

const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() })); //Only really required if the mock function is called in a test. This also passes but revised for consistency with other files: `const mockToastFn = vi.fn();`
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
let mockIsAdmin: boolean = true;
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile, isAdmin: mockIsAdmin }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  effects.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  mockIsAdmin = true;
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const country = {
  id: 'country-1',
  name: 'Country',
  code: 'C-001',
  currency_symbol: '£',
  is_active: true,
  created_by: 'user1',
  created_at: 'now',
  updated_at: 'now',
};

test('Create Country: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_country') return Promise.resolve({ data: 'country-1', error: null });
    if (fn === 'get_countries') return Promise.resolve({ data: [country], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  // mockIsAdmin = { isAdmin: true };
  const { createCountry } = useCountries();
  expect(effects).toHaveLength(1);
  await effects.shift()!(); 
  const res = await createCountry('Country', 'C-001', '£');
  expect(res).toEqual({ data: 'country-1', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('create_country', {
    p_name: 'Country',
    p_code: 'C-001',
    p_currency: '£',
  });
  expect(mockToastFn).not.toHaveBeenCalled();
  expect(supabase.rpc).toHaveBeenCalledWith('get_countries');
});

test('Create Country: defaults code and currency', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_country') return Promise.resolve({ data: 'country-2', error: null });
    return Promise.resolve({ data: [], error: null });
  });
  // mockIsAdmin = { isAdmin: true };
  const { createCountry } = useCountries();
  const res = await createCountry('Country2', null, null);
  expect(res).toEqual({ data: 'country-2', error: null });
  expect(supabase.rpc).toHaveBeenCalledWith('create_country', {
    p_name: 'Country2',
    p_code: null,
    p_currency: null,
  });
});

test('Create Country: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  mockIsAdmin = false;
  const { createCountry } = useCountries();
  await expect(createCountry('Country', null, null)).rejects.toThrow('Only admins can create countries');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Create Country: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'RPC failure' } });
  mockIsAdmin = true;
  const { createCountry } = useCountries();
  const res = await createCountry('Country', 'C-001', '£');
  expect(res).toEqual({ data: null, error: 'RPC failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Create Country: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_country') return Promise.resolve({ data: 'country-1', error: null });
    if (fn === 'get_countries') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: null });
  });
  mockIsAdmin = true;
  const { createCountry } = useCountries();
  const res = await createCountry('Country', null, null);
  expect(res).toEqual({ data: 'country-1', error: null });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Create Country: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'create_country') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  mockIsAdmin = true;
  const { createCountry } = useCountries();
  const res = await createCountry('Country', null, null);
  expect(res).toEqual({ data: null, error: 'Network failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Update Country: RCP succeeds and refetches', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_country') return Promise.resolve({ data: { id: 'country-1' }, error: null });
    if (fn === 'get_countries') return Promise.resolve({ data: [country], error: null });
    return Promise.resolve({ data: null, error: null });
  });
  mockIsAdmin = true;
  const { updateCountry } = useCountries();
  expect(effects).toHaveLength(1);
  await effects.shift()!();
  const res = await updateCountry('country-1', 'nameUpdated1', 'UP', '£', false);
  expect(res).toEqual({ data: {id: "country-1"}, error: undefined });
  expect(supabase.rpc).toHaveBeenCalledWith('update_country', {
    p_id: 'country-1',
    p_name: 'nameUpdated1',
    p_code: 'UP',
    p_currency: '£',
    p_is_active: false,
  });
  expect(mockToastFn).not.toHaveBeenCalled();
  expect(supabase.rpc).toHaveBeenCalledWith('get_countries');
});

test('Update Country: rejects non-admin before RPC', async () => {
  mockProfile = { role: 'associate' };
  mockIsAdmin = false;
  const { updateCountry } = useCountries();
  await expect(updateCountry('country-1', 'Updated' )).rejects.toThrow('Only admins can update countries');
  expect(supabase.rpc).not.toHaveBeenCalled();
});

test('Update Country: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Update failed' } });
  mockIsAdmin = true;
  const { updateCountry } = useCountries();
  const res = await updateCountry('country-1', 'Updated', null, null, null);
  expect(res).toEqual({ data: null, error: 'Update failed' });
});

test('Update Country: still reports success if internal refetch fails', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_country') return Promise.resolve({ data: true, error: null });
    if (fn === 'get_countries') return Promise.resolve({ data: null, error: { message: 'refresh failed' } });
    return Promise.resolve({ data: null, error: undefined });
  });
  mockIsAdmin = true;
  const { updateCountry } = useCountries();
  const res = await updateCountry('country-1', null, null, null, false);
  expect(res).toEqual({ data: true, error: undefined });
  expect(stateSetters[2]).toHaveBeenCalledWith('refresh failed');
});

test('Update Country: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'update_country') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: null, error: null });
  });
  mockIsAdmin = true;
  const { updateCountry } = useCountries();
  const res = await updateCountry('country-1', null, 'UP', null, null,);
  expect(res).toEqual({ data: null, error: 'Network failure' });
  expect(mockToastFn).toHaveBeenCalledWith(expect.objectContaining({ variant: 'destructive' }));
});

test('Refetch success updates entities and clears error', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [country], error: undefined });
  const { refetch } = useCountries();
  await refetch();
  expect(stateSetters[0]).toHaveBeenCalledWith([country]);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
  expect(stateSetters[2]).toHaveBeenCalledWith(undefined);
});

test('Refetch failure sets error and loading false', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: null, error: { message: 'Fetch failed' } });
  const { refetch } = useCountries();
  await refetch();
  expect(stateSetters[2]).toHaveBeenCalledWith('Fetch failed');
  expect(stateSetters[1]).toHaveBeenLastCalledWith(false);
});