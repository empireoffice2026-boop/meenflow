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
await put('companies/nkk/roles/role-sales', { name: 'Salesperson', permissions: ['createSales', 'manageCustomers'] });
await put('companies/nkk/mainCustomers/m1', { name: 'Metro Fish Traders', phone: '' });
for (const [uid, name, roleId, billCode] of [
  ['owner', 'Market Owner', 'role-owner', 'O'],
  ['rashid', 'Rashid', 'role-sales', 'R'],
]) {
  const email = `${uid}@example.test`;
  await call(AUTH, 'POST', { localId: uid, email, password: PASSWORD });
  await put(`members/${uid}`, { companyId: 'nkk', name, email, roleId, billCode, active: true });
}
console.log('Local emulators seeded.');
