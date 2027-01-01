// Fills the LOCAL emulators with a test company. It cannot reach the real
// project: the addresses and the demo- project id below are fixed.
const P = 'demo-meenflow';
const AUTH = `http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/projects/${P}/accounts`;
const DB = `http://127.0.0.1:8181/v1/projects/${P}/databases/(default)/documents`;
const headers = { Authorization: 'Bearer owner', 'Content-Type': 'application/json' };
const PASSWORD = 'local-test-1';

const val = (v) =>
  typeof v === 'string' ? { stringValue: v }
  : typeof v === 'boolean' ? { booleanValue: v }
  : Number.isInteger(v) ? { integerValue: v }
  : typeof v === 'number' ? { doubleValue: v }
  : Array.isArray(v) ? { arrayValue: { values: v.map(val) } }
  : { mapValue: { fields: fields(v) } };
const fields = (o) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, val(v)]));

async function call(url, method, body) {
  const r = await fetch(url, { method, headers, body: JSON.stringify(body) });
  if (!r.ok) throw new Error(`${method} ${url}: ${await r.text()}`);
}
const put = (path, data) => call(`${DB}/${path}`, 'PATCH', { fields: fields(data) });

await put('companies/nkk', { name: 'Emulator Fish Co' });
await put('companies/nkk/roles/role-sales', { name: 'Salesperson', permissions: ['createSales'] });
await put('companies/nkk/roles/role-office', { name: 'Office', permissions: ['manageCustomers'] });
await put('companies/nkk/roles/role-collector', { name: 'Payment Collector', permissions: ['collectPayments'] });
await put('companies/nkk/locations/l1', { name: 'Aluva', collectorIds: ['babu'] });
await put('companies/nkk/roles/role-lr', { name: 'LR Entry', permissions: ['createLR'] });
await put('companies/nkk/roles/role-receiver', { name: 'Intake', permissions: ['acceptVehicles'] });
await put('companies/nkk/roles/role-allocator', { name: 'Allocation & Price', permissions: ['allocateBoxes', 'setBottomPrice'] });
await put('companies/nkk/roles/role-boxes', { name: 'Box Keeper', permissions: ['manageCrates'] });
await put('companies/nkk/items/i1', { name: 'Neymeen' });
await put('companies/nkk/suppliers/s1', { name: 'Goa Marine', originLocation: 'Goa', isCommission: true, defaultCommissionPercent: 6 });
await put('companies/nkk/mainCustomers/m1', { name: 'Metro Fish Traders', phone: '', locationId: 'l1' });
for (const [uid, name, roleId, billCode] of [
  ['owner', 'Market Owner', 'role-owner', 'O'],
  ['rashid', 'Rashid', 'role-sales', 'R'],
  ['night', 'Night LR', 'role-lr', 'L'],
  ['dock', 'Dock', 'role-receiver', 'D'],
  ['share', 'Allocator', 'role-allocator', 'A'],
  ['desk', 'Office Desk', 'role-office', 'F'],
  ['babu', 'Babu', 'role-collector', 'B'],
  ['keeper', 'Box Keeper', 'role-boxes', 'K'],
]) {
  const email = `${uid}@example.test`;
  await call(AUTH, 'POST', { localId: uid, email, password: PASSWORD });
  await put(`members/${uid}`, { companyId: 'nkk', name, email, roleId, billCode, active: true });
}
console.log('Local emulators seeded.');
