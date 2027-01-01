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
      put('members/office', member('office', 'role-office', 'F')),
      put('members/night', member('night', 'role-lr', 'L')),
      put('members/keeper', member('keeper', 'role-boxes', 'K')),
      put('members/admin', member('admin', 'role-admin', 'A')),
      put('members/gone', member('gone', 'role-owner', 'G', { active: false })),
      put('members/other', member('other', 'role-owner', 'X', { companyId: 'rival' })),
      put(`${C}/roles/role-sales`, { name: 'Sales', permissions: ['createSales'] }),
      put(`${C}/roles/role-office`, { name: 'Office', permissions: ['manageCustomers'] }),
      put(`${C}/roles/role-receiver`, { name: 'Dock', permissions: ['acceptVehicles', 'allocateBoxes'] }),
      put(`${C}/roles/role-lr`, { name: 'LR', permissions: ['createLR'] }),
      put(`${C}/roles/role-boxes`, { name: 'Boxes', permissions: ['manageCrates'] }),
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
  await assertSucceeds(bill('rashid', 'MF-R-1004', { inv: { boxesTaken: 2, boxType: 'Crate' } }));
});

test('bad bills are refused', async () => {
  await assertFails(bill('rashid', 'MF-N-1001'));
  await assertFails(bill('nizar', 'MF-N-1001'));
  await assertFails(bill('recv', 'MF-D-1001'));
  await assertFails(bill('rashid', 'MF-R-1001', { boxes: 11 }));
  await assertFails(bill('rashid', 'MF-R-1001', { boxes: -1 }));
  await assertFails(bill('rashid', 'MF-R-1001', { sold: 1 }));
  await assertFails(bill('rashid', 'MF-R-1001', { inv: { boxesTaken: 3 } }));
  await assertFails(bill('rashid', 'MF-R-1001', { inv: { boxesTaken: -1 } }));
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

const lr = (uid, id = 'l1', over = {}) => setDoc(doc(as(uid), `${C}/lrs/${id}`), {
  lrNumber: 'LR-1001', lines: [{ id: 'z', fish: 'Neymeen', boxes: 5, kgPerBox: 22 }], ...over,
});
const receive = (uid, id = 'l1', opId = uid) => setDoc(doc(as(uid), `${C}/consignments/${id}`), {
  opId, vehicleNumber: '', totals: { z: 5 }, allocated: { z: 0 }, bottom: { z: 0 },
});

test('only LR staff enter LRs, and a received LR is locked', async () => {
  await assertFails(lr('rashid'));
  await assertFails(lr('recv'));
  await assertFails(lr('night', 'l1', { lines: [] }));
  await assertSucceeds(lr('night'));
  await assertSucceeds(lr('night', 'l1', { lrNumber: 'LR-1002' }));
  await assertSucceeds(lr('night', 'l2'));
  await assertSucceeds(deleteDoc(doc(as('night'), `${C}/lrs/l2`)));
  await assertFails(receive('night'));
  await assertSucceeds(receive('recv'));
  await assertFails(lr('night'));
  await assertFails(deleteDoc(doc(as('owner'), `${C}/lrs/l1`)));
});

test('one LR cannot be received twice', async () => {
  await lr('night');
  const results = await Promise.allSettled([receive('recv', 'l1', 'a'), receive('owner', 'l1', 'b')]);
  assert.equal(results.filter((r) => r.status === 'fulfilled').length, 1);
});

test('supplier boxes: intake counts, the box keeper returns', async () => {
  const p = `${C}/supplierBoxes/s1`;
  const add = (uid, over = {}) => setDoc(doc(as(uid), p), { code: 'GM', boxes: 6, returnedBoxes: 0, ...over });
  const back = (uid, n) => updateDoc(doc(as(uid), p), { returnedBoxes: increment(n), returnedAt: 'x' });
  await assertFails(add('keeper'));
  await assertFails(add('recv', { boxes: 0 }));
  await assertFails(add('recv', { code: '' }));
  await assertSucceeds(add('recv'));
  await assertFails(back('recv', 1));
  await assertFails(back('keeper', 7));
  await assertSucceeds(back('keeper', 6));
  await assertFails(updateDoc(doc(as('keeper'), p), { boxes: 99 }));
  await assertFails(deleteDoc(doc(as('keeper'), p)));
});

test('fish boxes: the keeper collects, a salesperson only from customers', async () => {
  const move = (uid, id, over = {}) => setDoc(doc(as(uid), `${C}/boxMoves/${id}`), {
    boxType: 'Crate', boxes: 2, fromKind: 'customer', from: 'metro', fromName: 'Metro',
    to: '', createdBy: uid, createdAt: 'x', ...over,
  });
  await assertSucceeds(move('keeper', 'k1'));
  await assertSucceeds(move('keeper', 'k2', { fromKind: 'salesperson', from: 'rashid' }));
  await assertSucceeds(move('rashid', 'r1', { to: 'rashid' }));
  await assertFails(move('rashid', 'x'));
  await assertFails(move('rashid', 'x', { to: 'nizar' }));
  await assertFails(move('rashid', 'x', { to: 'rashid', fromKind: 'salesperson', from: 'nizar' }));
  await assertFails(move('recv', 'x'));
  await assertFails(move('keeper', 'x', { boxes: 0 }));
  await assertFails(move('keeper', 'x', { boxType: '' }));
  await assertFails(move('keeper', 'x', { createdBy: 'owner' }));
  await assertFails(updateDoc(doc(as('keeper'), `${C}/boxMoves/k1`), { boxes: 9 }));
  await assertFails(deleteDoc(doc(as('rashid'), `${C}/boxMoves/r1`)));
  await assertSucceeds(deleteDoc(doc(as('keeper'), `${C}/boxMoves/k1`)));
});

test('only the box keeper moves crates', async () => {
  const crate = (uid) => setDoc(doc(as(uid), `${C}/crates/CR-101`), { status: 'dispatched' });
  await assertFails(crate('rashid'));
  await assertFails(crate('recv'));
  await assertSucceeds(crate('keeper'));
  await assertSucceeds(crate('owner'));
  await assertSucceeds(getDocs(collection(as('rashid'), `${C}/crates`)));
});

test('payments', async () => {
  const pay = (uid, over = {}) => setDoc(doc(as(uid), `${C}/ledger/p1`), {
    partyName: 'Metro', debitAmount: 0, creditAmount: 100, createdBy: uid, ...over,
  });
  await assertFails(pay('recv'));
  await assertFails(pay('office', { creditAmount: -5 }));
  await assertFails(pay('office', { createdBy: 'owner' }));
  await assertSucceeds(pay('office'));
});

test('collectors take payments only in their own locations', async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const put = (p, d) => setDoc(doc(ctx.firestore(), p), d);
    await put('members/babu', member('babu', 'role-collector', 'B'));
    await put(`${C}/roles/role-collector`, { name: 'Collector', permissions: ['collectPayments'] });
    await put(`${C}/locations/l1`, { name: 'Aluva', collectorIds: ['babu'] });
    await put(`${C}/locations/l2`, { name: 'Kochi', collectorIds: ['rashid'] });
    await put(`${C}/mainCustomers/m1`, { name: 'Metro', locationId: 'l1' });
    await put(`${C}/mainCustomers/m2`, { name: 'Harbour', locationId: 'l2' });
    await put(`${C}/mainCustomers/m3`, { name: 'Old' });
  });
  let n = 0;
  const pay = (uid, partyName, mainCustomerId, over = {}) => setDoc(doc(as(uid), `${C}/ledger/c${n++}`), {
    partyName, mainCustomerId, debitAmount: 0, creditAmount: 100, createdBy: uid, ...over,
  });
  await assertSucceeds(pay('babu', 'Metro', 'm1'));
  await assertSucceeds(pay('babu', 'metro → Shop 2', 'm1'));
  await assertFails(pay('babu', 'Harbour', 'm2'));
  await assertFails(pay('babu', 'Harbour', 'm1'));
  await assertFails(pay('babu', 'Old', 'm3'));
  await assertFails(pay('babu', 'Metro', 'none'));
  await assertFails(pay('babu', 'Metro', 'm1', { debitAmount: 5 }));
  await assertFails(pay('babu', 'Metro', 'm1', { createdBy: 'owner' }));
  await assertFails(pay('recv', 'Metro', 'm1'));
  await assertFails(updateDoc(doc(as('babu'), `${C}/locations/l2`), { collectorIds: ['babu'] }));
  await assertFails(setDoc(doc(as('babu'), `${C}/mainCustomers/m9`), { name: 'New', locationId: 'l1' }));
  await assertSucceeds(setDoc(doc(as('office'), `${C}/locations/l3`), { name: 'Thrissur', collectorIds: ['babu'] }));
  await assertSucceeds(setDoc(doc(as('office'), `${C}/mainCustomers/m9`), { name: 'New', locationId: 'l3' }));
});

test('salespeople cannot add customers or take payments', async () => {
  await assertFails(setDoc(doc(as('rashid'), `${C}/mainCustomers/m9`), { name: 'New' }));
  await assertFails(setDoc(doc(as('rashid'), `${C}/ledger/p1`), {
    partyName: 'Metro', debitAmount: 0, creditAmount: 100, createdBy: 'rashid',
  }));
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
