import { test, expect, vi, beforeEach } from 'vitest';
import { render, fireEvent } from '@testing-library/react';
import ContactEditForm from '@/components/modals/subcomponents/EditContactForm';
import { Contact } from '@/hooks/useContacts';
import { ContactNote } from '@/hooks/useContactNotes';
import { ContactFormData } from '@/components/modals/EditContact';

let profileRole = 'admin';

vi.mock('@/hooks/useProfile', () => ({
  useProfile: () => ({ profile: { role: profileRole } }),
}));

const mockContact: Contact = {
  id: 'c1',
  name: 'Test Contact',
  email: null,
  gender: null,
  age_bracket: null,
  phone: null,
  street_address: null,
  postcode: null,
  region_id: 'r1',
  adults: 1,
  children_gt16: 0,
  children_lt16: 0,
  infant: false,
  allergies: false,
  vegetarian: false,
  hallal: false,
  status: 'inactive',
  delayed_days: 7,
  duration_request: null,
  notes: null,
  created_at: new Date().toISOString(),
  owner_id: 'u1',
  user_id: 'u1',
  referrer_code: '',
  attended_at: undefined,
};

const mockFormData: ContactFormData = {
  name: 'Test Contact',
  email: '',
  gender: null,
  age_bracket: null,
  phone: '',
  street_address: '',
  postcode: '',
  region_id: 'r1',
  adults: 1,
  children_gt16: 0,
  children_lt16: 0,
  status: 'inactive',
  delayed_days: 7,
  duration_request: 0,
  owner_id: 'u1',
  notes_new: '',
  sensitive: false,
  pinned: false,
};

const makeProps = (notes: ContactNote[]) => ({
  formData: mockFormData,
  selectedDays: new Set<number>(),
  onDayToggle: vi.fn(),
  openMap: {},
  maxDaysSelectable: 1,
  maxDuration: 6,
  onInputChange: vi.fn(),
  onGender: vi.fn(),
  onAgeChange: vi.fn(),
  onRegionChange: vi.fn(),
  onDivisionChange: vi.fn(),
  onStatusChange: vi.fn(),
  onSensitiveChange: vi.fn(),
  onPinnedChange: vi.fn(),
  onToggleNoteSensitive: vi.fn(),
  onToggleNotePinned: vi.fn(),
  handleSubmit: vi.fn(),
  isLoading: false,
  isLoadingRegions: false,
  isLoadingDivisions: false,
  isDirty: false,
  confirmDelete: false,
  deleting: false,
  condition1: false,
  condition2: false,
  condition3: false,
  setCondition1: vi.fn(),
  setCondition2: vi.fn(),
  setCondition3: vi.fn(),
  contact: mockContact,
  regions: [],
  divsRegion: [],
  notes,
  handleDelete: vi.fn(),
  setConfirmDelete: vi.fn(),
  setIgnoreCloseWarning: vi.fn(),
  handleClose: vi.fn(),
});

const mockNote: ContactNote = {
  id: 'n1',
  note: 'test',
  sensitive: false,
  pinned: false,
  created_by: 'u1',
  creator_name: 'A',
  created_at: new Date().toISOString()
};

beforeEach(() => {
  profileRole = 'admin';
});

test('Rendering: sensitive notes show placeholder for restricted roles', () => {
  profileRole = 'associate';
  const sensitiveNote: ContactNote = { ...mockNote, note: 'secret', sensitive: true };
  const props = makeProps([sensitiveNote]);
  const { container } = render(<ContactEditForm {...props} />);
  const textarea = container.querySelector('textarea[disabled]') as HTMLTextAreaElement | null;
  expect(textarea?.value).toBe('[Note marked as sensitive]');
});

// test('Rendering: sensitive notes show placeholder for restricted roles', () => {
//   profileRole = 'associate';
//   const sensitiveNote: ContactNote = { ...mockNote, note: 'secret', sensitive: true };
//   const props = makeProps([sensitiveNote]);
//   const { container } = render(<ContactEditForm {...props} />);
//   expect(container.textContent).toContain('[Note marked as sensitive]');
// });

test('Rendering: allowed roles see raw text', () => {
  profileRole = 'admin';
  const sensitiveNote: ContactNote = { ...mockNote, note: 'visible', sensitive: true };
  const props = makeProps([sensitiveNote]);
  const { container } = render(<ContactEditForm {...props} />);
  const textarea = container.querySelector('textarea[disabled]') as HTMLTextAreaElement | null;
  expect(textarea?.value).toBe('visible');
});

// test('Rendering: allowed roles see raw text', () => {
//   profileRole = 'admin';
//   const sensitiveNote: ContactNote = { ...mockNote, note: 'visible', sensitive: true };
//   const props = makeProps([sensitiveNote]);
//   const { container } = render(<ContactEditForm {...props} />);
//   expect(container.textContent).toContain('visible');
// });

test('onToggleNoteSensitive: calls handler with correct id and value', () => {
  profileRole = 'admin';
  const props = makeProps([mockNote]);
  const { container } = render(<ContactEditForm {...props} />);
  const checkboxes = container.querySelectorAll('input[type="checkbox"]');
  fireEvent.click(checkboxes[2]!);
  expect(props.onToggleNoteSensitive).toHaveBeenCalledWith('n1', true);
});

test('Disabled State: referrer and associate checkboxes disabled', () => {
  profileRole = 'referrer';
  const props = makeProps([mockNote]);
  const { container } = render(<ContactEditForm {...props} />);
  const checkboxes = container.querySelectorAll('input[type="checkbox"]');
  checkboxes.forEach((cb) => expect(cb).toBeDisabled());
});

