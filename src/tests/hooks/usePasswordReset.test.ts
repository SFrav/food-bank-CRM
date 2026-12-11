import { test, expect, vi, beforeEach } from 'vitest';
import { usePasswordReset } from '@/hooks/usePasswordReset';

const stateStore: any[] = [];
const stateSetters: any[] = [];
let renderCallIndex = 0;

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useMemo: (fn: any) => fn(),
  useEffect: vi.fn(),
  useRef: (init: any) => ({ current: init }),
  useState: (init: any) => {
    const idx = renderCallIndex++;
    if (!(idx in stateStore)) stateStore[idx] = init;
    const value = stateStore[idx];
    const setter = vi.fn((v: any) => {
      stateStore[idx] = typeof v === 'function' ? v(stateStore[idx]) : v;
    });
    stateSetters[idx] = setter;
    return [value, setter];
  },
}));

const mockToastFn = vi.fn();
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: mockToastFn, dismiss: vi.fn(), toasts: [] }) }));

const { mockRpcFn, mockResetPasswordForEmail, mockSetSession, mockUpdateUser } = vi.hoisted(() => ({
  mockRpcFn: vi.fn(),
  mockResetPasswordForEmail: vi.fn(),
  mockSetSession: vi.fn(),
  mockUpdateUser: vi.fn(),
}));

vi.mock('@/integrations/supabase/client', () => ({
  supabase: {
    rpc: mockRpcFn,
    auth: {
      resetPasswordForEmail: mockResetPasswordForEmail,
      setSession: mockSetSession,
      updateUser: mockUpdateUser,
    },
  },
}));

let mockProfile: any = { role: 'admin' };
vi.mock('@/hooks/useProfile', () => ({ useProfile: () => ({ profile: mockProfile }) }));

beforeEach(() => {
  stateStore.length = 0;
  stateSetters.length = 0;
  renderCallIndex = 0;
  vi.clearAllMocks();
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockProfile = { role: 'admin' };
  mockRpcFn.mockReset().mockResolvedValue({ error: null });
  mockResetPasswordForEmail.mockReset().mockResolvedValue({ error: null });
  mockSetSession.mockReset().mockResolvedValue({ error: null });
  mockUpdateUser.mockReset().mockResolvedValue({ error: null });
});

const renderHook = () => {
  renderCallIndex = 0;
  return usePasswordReset();
};

test('Validate reset email: empty email requires a value', () => {
  const { resetEmail, validateResetEmail, status, loading } = renderHook();
  expect(resetEmail).toBe('');
  expect(validateResetEmail).toBe('Email is required');
  expect(status).toBe('idle');
  expect(loading).toBe(false);
});

test('Validate reset email: rejects invalid format', () => {
  const hook = renderHook();
  hook.setResetEmail('not-an-email');
  const { validateResetEmail } = renderHook();
  expect(validateResetEmail).toBe('Invalid email format');
});

test('Validate reset email: accepts valid email', () => {
  const hook = renderHook();
  hook.setResetEmail('emma@example.com');
  const { validateResetEmail } = renderHook();
  expect(validateResetEmail).toBeNull();
});

test('Reset by Email: success sends reset email', async () => {
  const hook = renderHook();
  hook.setResetEmail('emma@example.com');
  const { executeResetByEmail } = renderHook();
  await executeResetByEmail();
  expect(mockResetPasswordForEmail).toHaveBeenCalledWith('emma@example.com', {
    redirectTo: 'https://localhost:8081/auth/recover',
  });
  expect(stateSetters[1]).toHaveBeenLastCalledWith('success');
  expect(stateSetters[0]).toHaveBeenCalledWith(true);
  expect(stateSetters[0]).toHaveBeenLastCalledWith(false);
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Email Sent',
    description: 'Check your inbox for password recovery instructions',
    variant: 'default',
  });
  expect(stateSetters[2]).toHaveBeenCalledWith('');
});

test('Reset by Email: no-op when email is invalid', async () => {
  const hook = renderHook();
  hook.setResetEmail('bad');
  const { executeResetByEmail } = renderHook();
  await executeResetByEmail();
  expect(mockResetPasswordForEmail).not.toHaveBeenCalled();
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Reset by Email: surfaces error result', async () => {
  mockResetPasswordForEmail.mockResolvedValue({ error: { message: 'Email failed' } });
  const hook = renderHook();
  hook.setResetEmail('emma@example.com');
  const { executeResetByEmail } = renderHook();
  await executeResetByEmail();
  expect(stateSetters[1]).toHaveBeenLastCalledWith('error');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'Email failed',
    variant: 'destructive',
  });
});

test('Reset by Email: returns network rejection result', async () => {
  mockResetPasswordForEmail.mockRejectedValue(new Error('Network failure'));
  const hook = renderHook();
  hook.setResetEmail('emma@example.com');
  const { executeResetByEmail } = renderHook();
  await executeResetByEmail();
  expect(stateSetters[1]).toHaveBeenLastCalledWith('error');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'Network failure',
    variant: 'destructive',
  });
});

test('Change by Password: RPC succeeds and resets password', async () => {
  const { executeChangeByPassword } = renderHook();
  await executeChangeByPassword('old', 'new');
  expect(mockRpcFn).toHaveBeenCalledWith('update_user_password', {
    p_old_password: 'old',
    p_new_password: 'new',
  });
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Success',
    description: 'Password reset',
    variant: 'default',
  });
  expect(stateSetters[0]).toHaveBeenCalledWith(true);
  expect(stateSetters[0]).toHaveBeenLastCalledWith(false);
});

test('Change by Password: rejects without profile before RPC', async () => {
  mockProfile = null;
  const { executeChangeByPassword } = renderHook();
  await executeChangeByPassword('old', 'new');
  expect(mockRpcFn).not.toHaveBeenCalled();
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Change by Password: returns RPC error result', async () => {
  mockRpcFn.mockResolvedValue({ error: { message: 'RPC failure' } });
  const { executeChangeByPassword } = renderHook();
  await executeChangeByPassword('old', 'new');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'RPC failure',
    variant: 'destructive',
  });
});

test('Change by Password: returns network rejection result', async () => {
  mockRpcFn.mockRejectedValue(new Error('Network failure'));
  const { executeChangeByPassword } = renderHook();
  await executeChangeByPassword('old', 'new');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'Network failure',
    variant: 'destructive',
  });
});

test('Change by Link: updateUser succeeds', async () => {
  const { executeChangeByLink } = renderHook();
  await executeChangeByLink('new-password');
  expect(mockUpdateUser).toHaveBeenCalledWith({ password: 'new-password' });
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Success',
    description: 'Password reset',
    variant: 'default',
  });
});

test('Change by Link: rejects without profile before updateUser', async () => {
  mockProfile = null;
  const { executeChangeByLink } = renderHook();
  await executeChangeByLink('new-password');
  expect(mockUpdateUser).not.toHaveBeenCalled();
  expect(mockToastFn).not.toHaveBeenCalled();
});

test('Change by Link: returns error result', async () => {
  mockUpdateUser.mockResolvedValue({ error: { message: 'Update failed' } });
  const { executeChangeByLink } = renderHook();
  await executeChangeByLink('new-password');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'Update failed',
    variant: 'destructive',
  });
});

test('Change by Link: returns network rejection result', async () => {
  mockUpdateUser.mockRejectedValue(new Error('Network failure'));
  const { executeChangeByLink } = renderHook();
  await executeChangeByLink('new-password');
  expect(mockToastFn).toHaveBeenCalledWith({
    title: 'Reset Failed',
    description: 'Network failure',
    variant: 'destructive',
  });
});

test('Set Session: calls supabase.auth.setSession with tokens', async () => {
  const { setSession } = renderHook();
  await setSession('access-token', 'refresh-token');
  expect(mockSetSession).toHaveBeenCalledWith({
    access_token: 'access-token',
    refresh_token: 'refresh-token',
  });
});

test('Set Session: swallows auth errors without throwing', async () => {
  mockSetSession.mockResolvedValue({ error: { message: 'bad token' } });
  const { setSession } = renderHook();
  await expect(setSession('access-token', 'refresh-token')).resolves.toBeUndefined();
  expect(mockSetSession).toHaveBeenCalledWith({
    access_token: 'access-token',
    refresh_token: 'refresh-token',
  });
});