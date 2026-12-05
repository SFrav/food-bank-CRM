import { useCallback } from 'react';
import { queryOptions, useMutation, useQuery, useQueryClient, type QueryKey } from '@tanstack/react-query';
import { supabase } from '@/integrations/supabase/client';
import { ViolationMessages } from '@/integrations/supabase/violations';
import { useToast } from '@/hooks/useToast';
import { queryKeys } from './queryKeys';

export interface ContactAllotment {
  allotment_id: string;
  division_id: string;
  contact_id: string;
  referrer_id: string;
  referrer_org: string;
  referrer_code: string;
  referrer_name: string;
  approver_org: string;
  approver_name: string;
  date: string;
  visit_num: number | null;
  attended: boolean | null;
  serving: boolean | null;
  served: boolean | null;
  visit_type: "referral" | "drop_in";
  updated_at: string;
}

export const allotmentQueryOptions = (contactId: string | undefined) =>
  queryOptions({
    queryKey: queryKeys.allotment(contactId),
    enabled: !!contactId,
    queryFn: async () => {
      const { data, error } = await supabase.rpc('get_allotment', { p_contact_id: contactId });
      if (error) throw error;
      return (data ?? []) as ContactAllotment[];
    },
  });

type Result = { success: true } | { success: false; error?: string };

const toResult = async (promise: Promise<unknown>): Promise<Result> => {
  try {
    await promise;
    return { success: true };
  } catch (err) {
    return { success: false, error: (err as { message?: string }).message };
  }
};

const violationMessage = (err: unknown, fallback: string): string => {
  try {
    ViolationMessages(err, fallback);
  } catch (e: any) {
    return e?.message ?? fallback;
  }
  return fallback;
};

type Snapshot = [QueryKey, ContactAllotment[] | undefined][];

function useAllotmentMutation<TVars>({
  mutationFn,
  patch,
  invalidate = [queryKeys.allotment()],
  errorMessage,
}: {
  mutationFn: (vars: TVars) => Promise<void>;
  patch?: (old: ContactAllotment[], vars: TVars) => ContactAllotment[];
  errorMessage: string;
  invalidate?: QueryKey[];
}) {
  const { toast } = useToast();
  const queryClient = useQueryClient();
  const allotmentKey = queryKeys.allotment();

  return useMutation({
    mutationFn,
    onMutate: async (vars: TVars): Promise<{ snapshots: Snapshot }> => {
      if (!patch) return { snapshots: [] };
      await queryClient.cancelQueries({ queryKey: allotmentKey });
      const snapshots = queryClient.getQueriesData<ContactAllotment[]>({ queryKey: allotmentKey });
      queryClient.setQueriesData<ContactAllotment[]>({ queryKey: allotmentKey }, (old) =>
        old ? patch(old, vars) : old
      );
      return { snapshots };
    },
    onError: (err, _vars, context) => {
      context?.snapshots.forEach(([key, data]) => queryClient.setQueryData(key, data));
      toast({ title: 'Error', description: violationMessage(err, errorMessage), variant: 'destructive' });
    },
    onSettled: async () => {
      await Promise.all(invalidate.map((key) => queryClient.invalidateQueries({ queryKey: key })));
    },
  });
}

export const useContactAllotment = (contactId: string | undefined) => {
  const { toast } = useToast();
  const queryClient = useQueryClient();
  const query = useQuery(allotmentQueryOptions(contactId));
  const allotmentKey = queryKeys.allotment(contactId);

  const allotment = query.data ?? []; 

  const attendance = useAllotmentMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase.rpc('mark_allotment_attendance', { p_id: id });
      if (error) throw error;
    },
    patch: (old, id) => old.map((a) => (a.allotment_id === id ? { ...a, attended: true } : a)),
    errorMessage: 'Could not mark attendance',
  });

  const serving = useAllotmentMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase.rpc('mark_allotment_serving', { p_id: id });
      if (error) throw error;
    },
    patch: (old, id) => old.map((a) => (a.allotment_id === id ? { ...a, serving: !a.serving } : a)),
    errorMessage: 'Could not update serving status',
  });

  const served = useAllotmentMutation({
    mutationFn: async (id: string) => {
      const { error } = await supabase.rpc('mark_allotment_served', { p_id: id });
      if (error) throw error;
    },
    patch: (old, id) => old.map((a) => (a.allotment_id === id ? { ...a, served: true } : a)),
    errorMessage: 'Could not mark as served',
  });

  const discretionary = useMutation({
    mutationFn: async (vars: { type: "referral" | "drop_in" | ""; note: string; userId: string }) => {
      if (!contactId) throw new Error('Invalid selection');
      const { error } = await supabase.rpc('insert_allotment_discretionary', {
        p_contact_id: contactId,
        p_user_id: vars.userId,
        p_type: vars.type || "drop_in",
        p_date: new Date().toISOString(),
        p_note: vars.note,
      });
      if (error) throw error;
    },
    onError: (err) => {
      toast({ title: 'Error', description: violationMessage(err, 'Failed to insert discretionary allotment'), variant: 'destructive' });
    },
    onSettled: async () => {
      await queryClient.invalidateQueries({ queryKey: queryKeys.allotment() });
    },
  });

  const { mutateAsync: markAttendanceAsync } = attendance;
  const { mutateAsync: markServingAsync } = serving;
  const { mutateAsync: markServedAsync } = served;
  const { mutateAsync: insertDiscretionaryAsync } = discretionary;

  const markAttendance = useCallback(async (id: string) => toResult(markAttendanceAsync(id)), [markAttendanceAsync]);
  const markAllotmentServing = useCallback(async (id: string) => toResult(markServingAsync(id)), [markServingAsync]);
  const markServed = useCallback(async (id: string) => toResult(markServedAsync(id)), [markServedAsync]);
  const insertDiscretionary = useCallback(async (vars: { type: "referral" | "drop_in" | ""; note: string; userId: string }) => toResult(insertDiscretionaryAsync(vars)), [insertDiscretionaryAsync]);

  // const refetch = useCallback(async () => { await query.refetch(); }, [query.refetch]);

  return {
    allotment,
    loading: query.isLoading || attendance.isPending || serving.isPending ||
      served.isPending || discretionary.isPending,
    error: query.error,
    markAttendance: markAttendance,
    markAllotmentServing: markAllotmentServing,
    markServed: markServed,
    insertDiscretionary: insertDiscretionary,
    // refetch: () => query.refetch(),
  };
};