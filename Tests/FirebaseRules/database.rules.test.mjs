import { after, before, beforeEach, test } from 'node:test';
import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { get, ref, remove, set, update } from 'firebase/database';

// A demo project and explicit loopback address prevent these tests reaching production.
const projectId = 'demo-yarminsk-rules';
let environment;
const card = (uid, fields = {}) => ({
  id: `card-${uid}`, userId: uid, cardHolder: 'TEST ONLY',
  discount: 10, qrData: `QR-${uid}`, phone: '', ...fields,
});
const database = (uid) => uid === null
  ? environment.unauthenticatedContext().database()
  : environment.authenticatedContext(uid).database();
const seed = async (uid, value = card(uid)) => environment.withSecurityRulesDisabled(
  async context => set(ref(context.database(), `discount/${uid}`), value),
);

before(async () => {
  environment = await initializeTestEnvironment({
    projectId,
    database: {
      host: '127.0.0.1', port: 19000,
      rules: await readFile(new URL('../../Configuration/Firebase/database.rules.json', import.meta.url), 'utf8'),
    },
  });
});
beforeEach(async () => environment.clearDatabase());
after(async () => environment?.cleanup());

test('anonymous users cannot read or write cards', { timeout: 10000 }, async () => {
  await seed('alice');
  const db = database(null);
  await assertFails(get(ref(db, 'discount/alice')));
  await assertFails(set(ref(db, 'discount/anonymous'), card('anonymous')));
  await assertFails(remove(ref(db, 'discount/alice')));
});

test('authenticated owners can create, read, edit contact details, and delete their own card', async () => {
  const db = database('alice');
  await assertSucceeds(set(ref(db, 'discount/alice'), card('alice')));
  const saved = await assertSucceeds(get(ref(db, 'discount/alice')));
  assert.deepEqual(saved.val(), card('alice'));
  await assertSucceeds(update(ref(db, 'discount/alice'), { cardHolder: 'UPDATED TEST', phone: '+375291234567' }));
  await assertSucceeds(remove(ref(db, 'discount/alice')));
  assert.equal((await get(ref(db, 'discount/alice'))).exists(), false);
});

test('another authenticated account cannot read, overwrite, edit, or delete a card', async () => {
  await seed('alice');
  const db = database('bob');
  await assertFails(get(ref(db, 'discount/alice')));
  await assertFails(set(ref(db, 'discount/alice'), card('bob')));
  await assertFails(update(ref(db, 'discount/alice'), { phone: 'ATTACK' }));
  await assertFails(remove(ref(db, 'discount/alice')));
});

test('root, collection listing and other database nodes are denied', async () => {
  await seed('alice');
  const db = database('alice');
  for (const path of ['', 'discount', 'users', 'admin']) {
    await assertFails(get(path ? ref(db, path) : ref(db)));
  }
  await assertFails(set(ref(db, 'users/alice'), { role: 'admin' }));
  await assertFails(update(ref(db), { 'discount/alice/phone': 'OWN', 'discount/bob/phone': 'OTHER' }));
});

test('an arbitrary admin claim does not grant cross-account client access', async () => {
  await seed('alice');
  const db = environment.authenticatedContext('bob', { admin: true }).database();
  await assertFails(get(ref(db, 'discount/alice')));
  await assertFails(remove(ref(db, 'discount/alice')));
});

for (const [label, fields] of Object.entries({
  'elevated discount': { discount: 99 },
  'overflowing discount': { discount: 1e30 },
  'negative discount': { discount: -1 },
  'boolean discount': { discount: true },
  'string discount': { discount: '10' },
  'another user ID': { userId: 'bob' },
  'empty ID': { id: '' },
  'empty QR': { qrData: '' },
  'empty holder': { cardHolder: '' },
  'missing phone': { phone: null },
  'oversized phone': { phone: '1'.repeat(33) },
  'oversized name': { cardHolder: 'A'.repeat(201) },
  'unknown field': { role: 'admin' },
})) {
  test(`creation rejects ${label}`, async () => {
    await assertFails(set(ref(database('alice'), 'discount/alice'), card('alice', fields)));
  });
}

test('owners cannot change discount, card ID, user ID or QR after creation', async () => {
  await seed('alice');
  const db = database('alice');
  for (const [field, value] of Object.entries({ discount: 20, id: 'new-id', userId: 'bob', qrData: 'OTHER' })) {
    await assertFails(update(ref(db, 'discount/alice'), { [field]: value }));
  }
  await assertFails(remove(ref(db, 'discount/alice/id')));
  await assertFails(remove(ref(db, 'discount/alice/discount')));
});

test('owners can read and delete legacy cards without migrating customer data', async () => {
  const legacy = { cardHolder: 'LEGACY TEST', discount: 20 };
  await seed('alice', legacy);
  const db = database('alice');
  assert.deepEqual((await assertSucceeds(get(ref(db, 'discount/alice')))).val(), legacy);
  await assertFails(get(ref(database('bob'), 'discount/alice')));
  await assertSucceeds(remove(ref(db, 'discount/alice')));
});

test('an existing server-assigned discount can be preserved but not escalated by its owner', async () => {
  await seed('alice', card('alice', { discount: 20 }));
  const db = database('alice');
  await assertSucceeds(update(ref(db, 'discount/alice'), { phone: '+375291234567' }));
  await assertFails(update(ref(db, 'discount/alice'), { discount: 30 }));
  assert.equal((await get(ref(db, 'discount/alice/discount'))).val(), 20);
});
