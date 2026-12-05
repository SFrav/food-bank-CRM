import { test, expect, vi, beforeEach } from 'vitest';
import { useNotifications, useUnreadNotificationCount } from '@/hooks/useNotifications';

vi.mock('react', () => ({
  useCallback: (fn: any, _d: any) => fn,
  useMemo: (fn: any, _d: any) => fn(),
}));

let mockUser: { id: string } | null = { id: 'user1' };
vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ user: mockUser }) }));

const setQueriesData = vi.fn();
const getQueriesData = vi.fn().mockReturnValue([]);
const cancelQueries = vi.fn();
const invalidateQueries = vi.fn();
const setQueryData = vi.fn();
const getQueryData = vi.fn().mockReturnValue([]);
const mockClient = vi.fn().mockReturnValue({ setQueriesData, getQueriesData, cancelQueries, invalidateQueries, setQueryData, getQueryData });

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
  vi.spyOn(console, 'error').mockImplementation(() => {}); //Suppress console logs
  mockUser = { id: 'user1' };
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch: vi.fn() });
  getQueryData.mockReturnValue([]);
  getQueriesData.mockReturnValue([]);
  (supabase.rpc as any).mockReset().mockResolvedValue({ error: null });
});

import { supabase } from '@/integrations/supabase/client';

const makeNotif = (over: any = {}) => ({
  id: 'n1',
  org_role: 'branch_manager',
  type: 'alert',
  title: 'Title',
  message: 'Message',
  link: '/notifications',
  is_read: false,
  created_at: new Date().toISOString(),
  ...over,
});

test('Data returned and query enabled with user', () => {
  const notifs = [makeNotif({ id: 'n1' }), makeNotif({ id: 'n2' })];
  mockQuery.mockReturnValue({ data: notifs, isLoading: false, error: null, refetch: vi.fn() });
  const { notifications } = useNotifications();
  expect(notifications).toHaveLength(2);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ queryKey: ['notifications', 'user1'], enabled: true }));
});

test('Query disabled without user', () => {
  mockUser = null;
  useNotifications();
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({ enabled: false, queryKey: ['notifications', undefined] }));
});

test('Unread filtering: bellNotifications and counts', () => {
  mockQuery.mockReturnValue({
    data: [makeNotif({ id: 'a' }), makeNotif({ id: 'b', is_read: true }), makeNotif({ id: 'c' })],
    isLoading: false, error: null, refetch: vi.fn(),
  });
  const { bellNotifications, unreadBellCount, unreadCount } = useNotifications();
  expect(bellNotifications.map((n) => n.id)).toEqual(['a', 'c']);
  expect(unreadBellCount).toBe(2);
  expect(unreadCount).toBe(2);
});

test('Loading and error passthrough', () => {
  mockQuery.mockReturnValue({ data: [], isLoading: true, error: new Error('test'), refetch: vi.fn() });
  const { loading, error } = useNotifications();
  expect(loading).toBe(true);
  expect(error?.message).toBe('test');
});

test('Mark as read: optimistic patch, success, invalidation', async () => {
  const { markAsRead } = useNotifications();
  const res = await markAsRead('n1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_notification_read', { p_id: 'n1' });
  const [key, updater] = setQueryData.mock.calls[0];
  expect(key).toEqual(['notifications', 'user1']);
  expect(updater([makeNotif({ id: 'n1', is_read: false })])[0]).toMatchObject({ is_read: true });
  expect(invalidateQueries).toHaveBeenCalledWith({ queryKey: ['notifications', 'user1'] });
});

//stderr - Error: RPC Fail
test('Mark as read: rollback on error and toast', async () => {
  const stale = [makeNotif({ id: 'n1', is_read: false })];
  getQueryData.mockReturnValue(stale);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('RPC Fail'));
  const { markAsRead } = useNotifications();
  const res = await markAsRead('n1');
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['notifications', 'user1'], stale);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Could not mark notification as read.', variant: 'destructive' });
});

test('Mark all as read: optimistic patch and RPC', async () => {
  const { markAllAsRead } = useNotifications();
  const res = await markAllAsRead();
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('mark_all_notifications_read');
  const [, updater] = setQueryData.mock.calls[0];
  const patched = updater([makeNotif({ id: 'a' }), makeNotif({ id: 'b', is_read: true })]);
  expect(patched.every((n) => n.is_read)).toBe(true);
});

//stderr - Error: RPC Fail
test('Mark all as read: rollback on error', async () => {
  const stale = [makeNotif({ is_read: false })];
  getQueryData.mockReturnValue(stale);
  (supabase.rpc as any).mockRejectedValueOnce(new Error('fail'));
  const { markAllAsRead } = useNotifications();
  const res = await markAllAsRead();
  expect(res.success).toBe(false);
  expect(setQueryData).toHaveBeenCalledWith(['notifications', 'user1'], stale);
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Could not mark all as read.', variant: 'destructive' });
});

test('Create notification: RPC args and success; no optimistic patch', async () => {
  const { createNotification } = useNotifications();
  const res = await createNotification('T', 'M', '/link', 'alert', 'u-target', 'branch_manager', 'cal-1');
  expect(res.success).toBe(true);
  expect(supabase.rpc).toHaveBeenCalledWith('create_notification', {
    p_title: 'T', p_message: 'M', p_link: '/link', p_type: 'alert',
    p_target_user: 'u-target', p_org_role: 'branch_manager', p_calendar_id: 'cal-1',
  });
  expect(setQueryData).not.toHaveBeenCalled();
});

test('Create notification: error surfaces and toasts', async () => {
  (supabase.rpc as any).mockRejectedValueOnce(new Error('test'));
  const { createNotification } = useNotifications();
  const res = await createNotification('T', 'M', '/link', 'alert');
  expect(res.success).toBe(false);
  expect(res.error).toBe('test');
  expect(mockToastFn).toHaveBeenCalledWith({ title: 'Error', description: 'Failed to post notification', variant: 'destructive' });
  expect(setQueryData).not.toHaveBeenCalled();
});

test('Refetch: delegates to query refetch', async () => {
  const refetch = vi.fn().mockResolvedValue({ data: undefined });
  mockQuery.mockReturnValue({ data: [], isLoading: false, error: null, refetch });
  const { refetch: ref } = useNotifications();
  await ref();
  expect(refetch).toHaveBeenCalled();
});

test('useUnreadNotificationCount: select computed over query data', () => {
  mockQuery.mockReturnValue({ data: 3, isLoading: false, error: null, refetch: vi.fn() });
  expect(useUnreadNotificationCount()).toBe(3);
  expect(mockQuery).toHaveBeenCalledWith(expect.objectContaining({
    queryKey: ['notifications', 'user1'],
    enabled: true,
    select: expect.any(Function),
  }));
});

test('useUnreadNotificationCount: returns 0 when data missing', () => {
  mockQuery.mockReturnValue({ data: undefined, isLoading: false, error: null, refetch: vi.fn() });
  expect(useUnreadNotificationCount()).toBe(0);
});