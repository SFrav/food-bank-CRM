import { test, expect, vi, beforeEach } from 'vitest';
import { useApplication } from '@/hooks/useApplication';

const stateSetters: any[] = [];

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useState: (init: any) => {
    const idx = stateSetters.length;
    stateSetters[idx] = vi.fn();
    return [init, stateSetters[idx]];
  },
  useEffect: vi.fn(),
}));


const { mockToastFn } = vi.hoisted(() => ({ mockToastFn: vi.fn() })); //Only really required if the mock function is called in a test. This also passes but revised for consistency with other files: `const mockToastFn = vi.fn();`
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { rpc: vi.fn() } }));

let mockProfile: any = { role: 'admin' };
let mockUser: any = { id: 'user1' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

beforeEach(() => {
  stateSetters.length = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockUser = { id: 'user1' };
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

// const application = {
//   id: 'application-1',
//   full_name: 'test applicant',
//   email: 'test@email.com',
//   p_phone: null,
//   country_id: 'country-1',
//   region_id: 'region-1',
//   entity_id: 'entity-1',
//   entity_name: 'Food Bank',
//   is_referrer: false,
//   is_head: true,
//   created_by: 'user1',
//   created_at: 'now',
//   updated_at: 'now',
// };

test('Create Application: RCP succeeds for head-entity applicant', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'validate_and_insert_holding') return Promise.resolve({ data: [{ holding_user_id: 'application-1', holding_entity_id: 'entity-1' }], error: null });
  });
  const { application } = useApplication();
  const res = await application('test@email.com', 'test applicant', 'country-1', 'region-1', 'entity-1', 'Food Bank', false, true);
  expect(res).toEqual({ success: true, error: null, userId: 'application-1', entityId: 'entity-1' });
  expect(supabase.rpc).toHaveBeenCalledWith('validate_and_insert_holding', {
    p_full_name: 'test applicant',
    p_email: 'test@email.com',
    p_phone: null,
    p_country_id: 'country-1',
    p_region_id: 'region-1',
    p_entity_id: 'entity-1',
    p_entity_name: 'Food Bank',
    p_is_referrer: false,
    p_is_head: true
  });
  expect(stateSetters[1]).toHaveBeenCalledWith(null);
  expect(stateSetters[0]).toHaveBeenCalledWith(true);
  expect(stateSetters[0]).toHaveBeenLastCalledWith(false);
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Create Application: RCP succeeds for non-head applicant', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'validate_and_insert_holding') return Promise.resolve({ data: [{ holding_user_id: 'application-2', holding_entity_id: 'entity-2' }], error: null });
  });
  const { application } = useApplication();
  const res = await application('test2@email.com', 'test two', 'country-1', 'region-1', 'entity-2', 'Food Bank', false, false);
  expect(res).toEqual({ success: true, error: null, userId: 'application-2', entityId: 'entity-2' });
  expect(supabase.rpc).toHaveBeenCalledWith('validate_and_insert_holding', {
    p_full_name: 'test two',
    p_email: 'test2@email.com',
    p_phone: null,
    p_country_id: 'country-1',
    p_region_id: 'region-1',
    p_entity_id: 'entity-2',
    p_entity_name: 'Food Bank',
    p_is_referrer: false,
    p_is_head: false
  });
  expect(stateSetters[1]).toHaveBeenCalledWith(null);
  expect(stateSetters[0]).toHaveBeenCalledWith(true);
  expect(stateSetters[0]).toHaveBeenLastCalledWith(false);
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Create Application: returns RPC error result', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [{ userId: null, entityId: null }], success: false, error: { message: 'RPC failure' } });
  const { application } = useApplication();
  const res = await application('test@email.com', 'test applicant', 'country-1', 'region-1', 'entity-1', 'Food Bank', false, false);
  expect(res).toEqual({ userId: null, entityId: null, success:false, error: 'RPC failure' });
});

test('Create Application: returns network rejection result', async () => {
  (supabase.rpc as any).mockImplementation((fn: string) => {
    if (fn === 'validate_and_insert_holding') return Promise.reject(new Error('Network failure'));
    return Promise.resolve({ data: [{ userId: null, entityId: null }], success: false, error: null });
  });
  const { application } = useApplication();
  const res = await application('test@email.com', 'test applicant', 'country-1', 'region-1', 'entity-1', 'Food Bank', false, false);
  expect(res).toEqual({ userId: null, entityId: null, success: false, error: 'Network failure' });
});

test('Reset clears state setters', async () => {
  (supabase.rpc as any).mockResolvedValue({ data: [{ userId: 'holding-user-1', entityId: 'entity-1' }], error: null });
  const { reset } = useApplication();
  reset();
  expect(stateSetters[0]).toHaveBeenCalledWith(false);
  expect(stateSetters[1]).toHaveBeenLastCalledWith(null);
});
