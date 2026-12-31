import { readFileSync } from 'node:fs';
import { before, beforeEach, after, test } from 'node:test';
import assert from 'node:assert/strict';
import {
  initializeTestEnvironment, assertFails, assertSucceeds,
} from '@firebase/rules-unit-testing';
import {
  doc, getDoc, getDocs, collection, query, where, setDoc, updateDoc,
  deleteDoc, writeBatch, increment, setLogLevel,
} from 'firebase/firestore';

setLogLevel('silent');
const C = 'companies/nkk';
let env;
const as = (uid) => env.authenticatedContext(uid).firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-meenflow',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());

const member = (name, roleId, billCode, extra = {}) => ({
  companyId: 'nkk', name, email: `${name}@x.test`, roleId, billCode, active: true, ...extra,
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    const put = (p, d) => setDoc(doc(db, p), d);
    await Promise.all([
      put(C, { name: 'NKK' }),
      put('members/owner', member('owner', 'role-owner', 'O')),
      put('members/rashid', member('rashid', 'role-sales', 'R')),
      put('members/nizar', member('nizar', 'role-sales', 'N')),
      put('members/recv', member('recv', 'role-receiver', 'D')),
      put('members/admin', member('admin', 'role-admin', 'A')),
      put('members/gone', member('gone', 'role-owner', 'G', { active: false })),
      put('members/other', member('other', 'role-owner', 'X', { companyId: 'rival' })),
      put(`${C}/roles/role-sales`, { name: 'Sales', permissions: ['createSales', 'manageCustomers'] }),
      put(`${C}/roles/role-receiver`, { name: 'Dock', permissions: ['acceptVehicles', 'allocateBoxes'] }),
      put(`${C}/roles/role-admin`, { name: 'Admin', permissions: ['manageUsers', 'createSales'] }),
      put(`${C}/roles/role-accounts`, { name: 'Accounts', permissions: ['viewAccounts'] }),
      put(`${C}/consignments/v1`, {
        vehicleNumber: 'KL-1', totals: { f1: 20 }, allocated: { f1: 10 }, bottom: { f1: 500 },
      }),
      put(`${C}/itemCosts/f1`, { costPerKg: 450 }),
      put(`${C}/allocations/a1`, {
        consignmentId: 'v1', fishItemId: 'f1', salespersonId: 'rashid', allocatedBoxes: 10, soldBoxes: 0,
      }),
    ]);
  });
});

function bill(uid, number, { boxes = 2, paid = 0, inv = {}, ledger = {}, skipLedger = false, sold = boxes, alloc = 'a1' } = {}) {
  const db = as(uid);
  const b = writeBatch(db);
  const i = {
    invoiceNumber: number, sellerId: uid, customerName: 'Metro', allocationId: alloc, lotId: 'f1',
    weightKg: 40, cratesIssued: boxes, ratePerKg: 600, totalAmount: 24000, paidAmount: paid, ...inv,
  };
  b.set(doc(db, `${C}/invoices/${number}`), i);
  b.update(doc(db, `${C}/allocations/${alloc}`), { soldBoxes: increment(sold), lastInvoice: number });
  if (!skipLedger && i.totalAmount > i.paidAmount) {
    b.set(doc(db, `${C}/ledger/bill-${number}`), {
      partyName: 'Metro', invoiceNumber: number, debitAmount: i.totalAmount - i.paidAmount,
      creditAmount: 0, createdBy: uid, ...ledger,
    });
  }
  return b.commit();
}

function allocate(uid, id, boxes, { delta = boxes } = {}) {
  const db = as(uid);
  const b = writeBatch(db);
  b.set(doc(db, `${C}/allocations/${id}`), {
    consignmentId: 'v1', fishItemId: 'f1', salespersonId: 'nizar', allocatedBoxes: boxes, soldBoxes: 0,
  });
  b.update(doc(db, `${C}/consignments/v1`), { 'allocated.f1': increment(delta), lastAllocationId: id });
  return b.commit();
}

function giveBack(uid, boxes) {
  const db = as(uid);
  const b = writeBatch(db);
  b.update(doc(db, `${C}/allocations/a1`), { allocatedBoxes: increment(-boxes) });
  b.update(doc(db, `${C}/consignments/v1`), { 'allocated.f1': increment(-boxes), lastAllocationId: 'a1' });
  return b.commit();
}

test('strangers, removed staff and other companies see nothing', async () => {
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), C)));
  for (const uid of ['stranger', 'gone', 'other']) {
    await assertFails(getDoc(doc(as(uid), C)));
    await assertFails(getDocs(collection(as(uid), `${C}/invoices`)));
    await assertFails(setDoc(doc(as(uid), `${C}/mainCustomers/x`), { name: 'x' }));
  }
  await assertFails(setDoc(doc(as('stranger'), 'members/stranger'), member('s', 'role-owner', 'S')));
  await assertFails(setDoc(doc(as('stranger'), 'companies/new'), { name: 'x' }));
});

test('staff can read shared data and the member list of their company', async () => {
  await assertSucceeds(getDocs(collection(as('rashid'), `${C}/consignments`)));
  await assertSucceeds(getDocs(query(collection(as('rashid'), 'members'), where('companyId', '==', 'nkk'))));
  await assertFails(getDocs(query(collection(as('rashid'), 'members'), where('companyId', '==', 'rival'))));
});

test('purchase cost is hidden from salespeople', async () => {
  await assertFails(getDocs(collection(as('rashid'), `${C}/itemCosts`)));
  await assertSucceeds(getDocs(collection(as('owner'), `${C}/itemCosts`)));
  await assertSucceeds(getDocs(collection(as('recv'), `${C}/itemCosts`)));
});

test('a bill updates stock and ledger together', async () => {
  await assertSucceeds(bill('rashid', 'MF-R-1001'));
  const a = await getDoc(doc(as('owner'), `${C}/allocations/a1`));
  assert.equal(a.data().soldBoxes, 2);
  await assertSucceeds(bill('rashid', 'MF-R-1002', { paid: 24000 }));
  await assertSucceeds(bill('rashid', 'MF-R-1003', { boxes: 0 }));
  await assertSucceeds(bill('owner', 'MF-O-1001'));
});

test('bad bills are refused', async () => {
  await assertFails(bill('rashid', 'MF-N-1001'));
  await assertFails(bill('nizar', 'MF-N-1001'));
  await assertFails(bill('recv', 'MF-D-1001'));
  await assertFails(bill('rashid', 'MF-R-1001', { boxes: 11 }));
  await assertFails(bill('rashid', 'MF-R-1001', { boxes: -1 }));
  await assertFails(bill('rashid', 'MF-R-1001', { sold: 1 }));
  await assertFails(bill('rashid', 'MF-R-1001', { skipLedger: true }));
  await assertFails(bill('rashid', 'MF-R-1001', { ledger: { debitAmount: 5 } }));
  await assertFails(bill('rashid', 'MF-R-1001', { inv: { totalAmount: 100 } }));
  await assertFails(bill('rashid', 'MF-R-1001', { inv: { sellerId: 'nizar' } }));
  await assertFails(bill('rashid', 'MF-R-1001', { inv: { lotId: 'f9' } }));
  await assertFails(setDoc(doc(as('rashid'), `${C}/invoices/MF-R-1001`), { invoiceNumber: 'MF-R-1001' }));
});

test('two phones cannot oversell or reuse a number', async () => {
  const results = await Promise.allSettled([
    bill('rashid', 'MF-R-1001', { boxes: 6 }),
    bill('rashid', 'MF-R-1002', { boxes: 6 }),
  ]);
  assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
  const a = await getDoc(doc(as('owner'), `${C}/allocations/a1`));
  assert.equal(a.data().soldBoxes, 6);
  await assertSucceeds(bill('rashid', 'MF-R-1003', { boxes: 1 }));
  await assertFails(bill('rashid', 'MF-R-1003', { boxes: 1 }));
});

test('bills and ledger entries cannot be changed or deleted', async () => {
  await bill('rashid', 'MF-R-1001');
  for (const p of [`${C}/invoices/MF-R-1001`, `${C}/ledger/bill-MF-R-1001`]) {
    await assertFails(updateDoc(doc(as('owner'), p), { customerName: 'x', debitAmount: 0 }));
    await assertFails(deleteDoc(doc(as('owner'), p)));
  }
});

test('sold boxes cannot be edited without a bill', async () => {
  await assertFails(updateDoc(doc(as('rashid'), `${C}/allocations/a1`), { soldBoxes: 3 }));
  await bill('rashid', 'MF-R-1001');
  await assertFails(updateDoc(doc(as('rashid'), `${C}/allocations/a1`), { soldBoxes: 0 }));
});

test('allocation cannot exceed the vehicle stock', async () => {
  await assertFails(allocate('rashid', 'a2', 1));
  await assertFails(allocate('recv', 'a2', 11));
  await assertFails(allocate('recv', 'a2', 5, { delta: 1 }));
  await assertSucceeds(allocate('recv', 'a2', 10));
  await assertFails(allocate('recv', 'a3', 1));
  await assertFails(updateDoc(doc(as('recv'), `${C}/consignments/v1`), { 'allocated.f1': 0 }));
});

test('unsold boxes can be returned by the seller, never sold ones', async () => {
  await bill('rashid', 'MF-R-1001', { boxes: 4 });
  await assertFails(giveBack('nizar', 1));
  await assertFails(giveBack('rashid', 7));
  await assertSucceeds(giveBack('rashid', 6));
  const v = await getDoc(doc(as('owner'), `${C}/consignments/v1`));
  assert.equal(v.data().allocated.f1, 4);
  await assertFails(bill('rashid', 'MF-R-1002', { boxes: 1 }));
});

test('bottom price needs its own permission', async () => {
  const set = (uid) => updateDoc(doc(as(uid), `${C}/consignments/v1`), { 'bottom.f1': 550 });
  await assertFails(set('recv'));
  await assertFails(set('rashid'));
  await assertSucceeds(set('owner'));
});

test('vehicle intake', async () => {
  const v = (uid, allocated = 0) => setDoc(doc(as(uid), `${C}/consignments/v2`), {
    vehicleNumber: 'GA', totals: { z: 5 }, allocated: { z: allocated }, bottom: { z: 0 },
  });
  await assertFails(v('rashid'));
  await assertFails(v('recv', 3));
  await assertSucceeds(v('recv'));
});

test('payments', async () => {
  const pay = (uid, over = {}) => setDoc(doc(as(uid), `${C}/ledger/p1`), {
    partyName: 'Metro', debitAmount: 0, creditAmount: 100, createdBy: uid, ...over,
  });
  await assertFails(pay('recv'));
  await assertFails(pay('rashid', { creditAmount: -5 }));
  await assertFails(pay('rashid', { createdBy: 'owner' }));
  await assertSucceeds(pay('rashid'));
});

test('nobody can raise their own access', async () => {
  await assertFails(updateDoc(doc(as('rashid'), 'members/rashid'), { roleId: 'role-owner' }));
  await assertFails(updateDoc(doc(as('admin'), 'members/admin'), { roleId: 'role-accounts' }));
  await assertFails(updateDoc(doc(as('admin'), 'members/nizar'), { roleId: 'role-owner' }));
  await assertFails(updateDoc(doc(as('admin'), 'members/owner'), { active: false }));
  await assertFails(setDoc(doc(as('admin'), 'members/new'), member('new', 'role-accounts', 'Z')));
  await assertFails(setDoc(doc(as('admin'), `${C}/roles/big`), { name: 'b', permissions: ['viewAccounts'] }));
  await assertFails(updateDoc(doc(as('admin'), `${C}/roles/role-admin`), { permissions: ['manageUsers', 'viewAccounts'] }));
  await assertSucceeds(setDoc(doc(as('admin'), 'members/new'), member('new', 'role-admin', 'Z')));
  await assertSucceeds(setDoc(doc(as('owner'), 'members/new2'), member('new2', 'role-sales', 'Z2')));
  await assertSucceeds(updateDoc(doc(as('owner'), 'members/nizar'), { active: false }));
  await assertFails(getDoc(doc(as('nizar'), C)));
});
