import { useState, useEffect, useCallback } from 'react';
import { supabase } from '@/integrations/supabase/client';
import { useAuth } from '@/hooks/useAuth';
import { useToast } from '@/hooks/useToast';
// import { profile } from './useProfile';
import { ViolationMessages } from '@/integrations/supabase/violations';

export interface Division {
  id: string;
  name: string;
  manager_id: string | null;
  head_id: string | null;
  entity_id: string | null;
  street_address: string | null;
  postcode: string | null;
  region_id: string | null;
  is_active: string | null;
  created_at: string;
}

const toError = (err: unknown, fallback: string) => {
  try {
    ViolationMessages(err, fallback);
  } catch (e: any) {
    return e?.message ?? fallback;
  }
  return fallback;
};

export function useDivisions(
  entityId?: string | null
) {
  const { user } = useAuth();
  const { toast } = useToast();
  const [divisions, setDivisions] = useState<Division[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | undefined | null>(undefined);

  const fetchDivisions = useCallback(async () => {
    if (!user) return;
    try {
      setLoading(true);
      setError(undefined);

      const { data, error: rpcErr } = entityId && entityId !== 'none'
        ? await supabase.rpc('get_divisions_by_entity', { p_entity_id: entityId })
        : await supabase.rpc('get_divisions_by_entity', { p_entity_id: null });

      if (rpcErr) throw rpcErr;
      setDivisions(data ?? []);
      return undefined; 
    } catch (err: unknown) {
      const error = err as { message?: string }; 
      // console.error('Error fetching divisions:', err);
      setError(error.message);
      setDivisions([]);
      return error.message;
    } finally {
      setLoading(false);
    }
  }, [user, entityId]);

  useEffect(() => {
    fetchDivisions();
  }, [fetchDivisions]);

  const createDivision = async (
    name: string, 
    entityId: string, 
    address: string, 
    postcode: string, 
    regionId: string,
    headId?: string | null
  ) => {
    try{
      const { data: divisionId, error: rpcErr } = await supabase.rpc('create_division', {
        p_name: name,
        p_entity_id: entityId,
        p_street_address: address,
        p_postcode: postcode,
        p_region_id: regionId,
        p_head_id: headId,
      });
      if (rpcErr) throw rpcErr;
      await fetchDivisions();
      //return data as string; // returns new division id
      return { divisionId, success: true }
    } catch (err: unknown) {
      const message = toError(err, 'Failed to create');
      // console.error(error);
      toast({ title: 'Error', description: message, variant: 'destructive' });
      return { success: false, error: message };
    }
  };

  const updateDivision = async (
    id: string,
    name: string,
    address: string | null, 
    postcode: string | null,
    regionId: string,
    entityId: string,
    headId?: string | null
  ) => {
    try{
      const { data, error: rpcErr } = await supabase.rpc('update_division', {
        p_id: id,
        p_name: name,
        p_entity_id: entityId,
        p_street_address: address,
        p_postcode: postcode,
        p_region_id: regionId,
        p_head_id: headId,
      });
      if (rpcErr) throw rpcErr;
      if (!rpcErr) await fetchDivisions();
      return { success: true };
    } catch (err: unknown) {
      const message = toError(err, 'Failed to update');
      // console.error(err);
      toast({ title: 'Error', description: message, variant: 'destructive' });
      return { data: null, error: message };
    }
  };

  const divManagerCheck = useCallback( async (id: string, role: string) => {
    if (['admin', 'head'].includes(role)) return { success: true };
    if (!id) {
      toast({ title: 'Error', description: 'Users with this role must be assigned to a branch', variant: 'destructive' });
      return { success: false };
    }
    setLoading(true);
    try {
      const { data, error: rpcErr } = await supabase.rpc('get_manager_by_division', {
        p_division_id: id,
      });
      if (rpcErr) throw rpcErr;
      if (!data) throw new Error('The selected division has no manager');
      return { success: true };
    } catch (err: unknown) {
      const message = toError(err, 'The selected division has no manager. Please assign one first');
      toast({ title: 'Error', description: message, variant: 'destructive' });
      return { success: false, error: message };
    } finally {
      setLoading(false);
    }
  }, [toast]);

  const deleteDivision = useCallback(
    async (id: string) => {
    try{
      const { data, error: rpcErr } = await supabase.rpc('delete_division', {
        p_id: id,
      });
      if (rpcErr) throw rpcErr;
      await fetchDivisions();
      return { success: true };
    } catch (err: unknown) {
      const message = toError(err, 'Failed to delete');
      toast({ title: 'Error', description: message, variant: 'destructive' });
      return { success: false, error: message };
    }
  }, [fetchDivisions]);

  return {
    divisions,
    loading,
    error,
    createDivision,
    updateDivision,
    deleteDivision,
    divManagerCheck,
    refetch: fetchDivisions,
  };
}