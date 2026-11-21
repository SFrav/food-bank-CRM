import { test, expect, vi } from 'vitest';
import { render, fireEvent } from '@testing-library/react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';

vi.mock('@/hooks/useProfile', () => ({
  useProfile: () => ({ profile: { role: 'admin' } }),
}));
vi.mock('@/hooks/useToast', () => ({ useToast: () => ({ toast: vi.fn(), dismiss: vi.fn(), toasts: [] }) }));
vi.mock('@/hooks/useDivisions', () => ({ useDivisions: () => ({ divisions: [], loading: false }) }));
vi.mock('@/hooks/useDivisionOpen', () => ({ useDivisionOpen: () => ({ openMap: {}, loading: false, fetchOpen: vi.fn() }) }));
vi.mock('@/components/modals/AddContact', () => ({ AddContactModal: () => null }));
vi.mock('@/components/modals/MergeContact', () => ({ MergeContactModal: () => null }));

import { ContactsTable } from '@/components/ContactsTable';

const queryClient = new QueryClient();
const renderWithProvider = (ui: React.ReactElement) =>
  render(<QueryClientProvider client={queryClient}>{ui}</QueryClientProvider>);

test('Contacts Table: row click triggers onEditContact', () => {
  const onEditContact = vi.fn();
  const contacts = [
    { id: 'c1', name: 'Test', email: null, gender: null, age_bracket: null, phone: null, street_address: null, postcode: null, region_id: null, status: 'inactive', delayed_days: 7, user_id: 'u1' } as any,
  ];
  const { getByText } = renderWithProvider(
    <ContactsTable
      contacts={contacts}
      isLoading={false}
      filterQueue={false}
      setFilterQueue={vi.fn()}
      onDuplicateAdd={vi.fn()}
      onEditContact={onEditContact}
      refetch={vi.fn()}
    />
  );
  const row = getByText('Test').closest('tr');
  if (row) fireEvent.click(row);
  expect(onEditContact).toHaveBeenCalledWith(contacts[0]);
});