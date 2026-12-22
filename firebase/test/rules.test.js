import { after, before, beforeEach, test } from 'node:test';
import { readFileSync } from 'node:fs';
import { assertFails, assertSucceeds, initializeTestEnvironment } from '@firebase/rules-unit-testing';
import {
  arrayRemove, arrayUnion, collection, deleteDoc, deleteField, doc, getDoc, getDocs,
  query, setDoc, updateDoc, where, writeBatch,
} from 'firebase/firestore';

const code = 'ABCD2345';
const newCode = 'WXYZ6789';
const ride = { date: new Date(), driverID: 'm1', passengerIDs: ['m2'], note: '' };
const group = {
  name: 'Praca', ownerID: 'ania', userIDs: ['ania', 'bartek'], inviteCode: code,
  members: { m1: { name: 'Ania', userID: 'ania' }, m2: { name: 'Bartek', userID: 'bartek' } },
};

let env;
const clients = new Map();
const db = (uid) => {
  if (!clients.has(uid)) {
    const context = uid ? env.authenticatedContext(uid) : env.unauthenticatedContext();
    clients.set(uid, context.firestore());
  }
  return clients.get(uid);
};
const groupRef = (uid) => doc(db(uid), 'groups/g');

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-mtravel',
    firestore: { rules: readFileSync(new URL('../firestore.rules', import.meta.url), 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const admin = context.firestore();
    await setDoc(doc(admin, 'groups/g'), group);
    await setDoc(doc(admin, 'groups/g/rides/r'), ride);
    await setDoc(doc(admin, `invites/${code}`), { groupID: 'g' });
  });
});

test('dane grupy widzą tylko jej członkowie', async () => {
  await assertSucceeds(getDoc(groupRef('bartek')));
  await assertSucceeds(getDocs(collection(db('bartek'), 'groups/g/rides')));
  await assertSucceeds(getDocs(query(collection(db('bartek'), 'groups'), where('userIDs', 'array-contains', 'bartek'))));
  for (const uid of ['obcy', null]) {
    await assertFails(getDoc(groupRef(uid)));
    await assertFails(getDocs(collection(db(uid), 'groups/g/rides')));
    await assertFails(setDoc(doc(db(uid), 'groups/g/rides/x'), ride));
    await assertFails(deleteDoc(doc(db(uid), 'groups/g/rides/r')));
  }
  await assertFails(getDocs(collection(db('obcy'), 'groups')));
});

test('nową grupę zakłada się razem z kodem i tylko dla siebie', async () => {
  const create = (uid, data) => {
    const batch = writeBatch(db(uid));
    batch.set(doc(db(uid), 'groups/nowa'), data);
    batch.set(doc(db(uid), `invites/${newCode}`), { groupID: 'nowa' });
    return batch.commit();
  };
  const mine = { ...group, ownerID: 'celina', userIDs: ['celina'], inviteCode: newCode };
  await assertFails(create('celina', { ...mine, userIDs: ['celina', 'ania'] }));
  await assertFails(create('celina', { ...mine, ownerID: 'ania' }));
  await assertFails(create('celina', { ...mine, name: '' }));
  await assertSucceeds(create('celina', mine));
});

test('dołączyć można tylko z aktualnym kodem i tylko samemu', async () => {
  const join = (joinCode, extra = {}) =>
    updateDoc(groupRef('celina'), { userIDs: arrayUnion('celina'), joinCode, ...extra });
  await assertFails(join('ZLYKOD22'));
  await assertFails(updateDoc(groupRef('celina'), { userIDs: arrayUnion('celina') }));
  await assertFails(join(code, { name: 'Przejęta' }));
  await assertFails(join(code, { ownerID: 'celina' }));
  await assertFails(updateDoc(groupRef('celina'), { userIDs: arrayUnion('celina', 'obcy'), joinCode: code }));
  await assertFails(updateDoc(groupRef('celina'), { userIDs: ['celina'], joinCode: code }));
  await assertSucceeds(join(code));
  await assertSucceeds(updateDoc(groupRef('celina'), { 'members.m3': { name: 'Celina', userID: 'celina' } }));
});

test('kodów nie da się wylistować ani podrobić', async () => {
  await assertSucceeds(getDoc(doc(db('celina'), `invites/${code}`)));
  await assertFails(getDoc(doc(db(null), `invites/${code}`)));
  await assertFails(getDocs(collection(db('celina'), 'invites')));
  await assertFails(setDoc(doc(db('celina'), `invites/${newCode}`), { groupID: 'g' }));
  await assertFails(setDoc(doc(db('ania'), `invites/${newCode}`), { groupID: 'g' }));
  await assertFails(setDoc(doc(db('ania'), `invites/${code}`), { groupID: 'inna' }));
  await assertFails(deleteDoc(doc(db('celina'), `invites/${code}`)));
});

test('właściciel odłącza osobę i wymienia kod', async () => {
  const remove = (uid, target) => {
    const batch = writeBatch(db(uid));
    batch.update(groupRef(uid), {
      userIDs: arrayRemove(target), inviteCode: newCode, [`members.${target}`]: deleteField(),
    });
    batch.delete(doc(db(uid), `invites/${code}`));
    batch.set(doc(db(uid), `invites/${newCode}`), { groupID: 'g' });
    return batch.commit();
  };
  await assertFails(remove('bartek', 'ania'));
  await assertSucceeds(remove('ania', 'bartek'));
  await assertFails(updateDoc(groupRef('bartek'), { userIDs: arrayUnion('bartek'), joinCode: code }));
});

test('własność może przekazać tylko właściciel, a odejść może każdy', async () => {
  await assertFails(updateDoc(groupRef('bartek'), { ownerID: 'bartek' }));
  await assertFails(updateDoc(groupRef('ania'), { userIDs: arrayRemove('ania') }));
  await assertSucceeds(updateDoc(groupRef('ania'), { userIDs: arrayRemove('ania'), ownerID: 'bartek' }));
  await assertFails(getDoc(groupRef('ania')));
});

test('członek może odejść sam', async () => {
  await assertSucceeds(updateDoc(groupRef('bartek'), { userIDs: arrayRemove('bartek') }));
});

test('przejazdy muszą być poprawne', async () => {
  const save = (data) => setDoc(doc(db('bartek'), 'groups/g/rides/r'), data);
  await assertSucceeds(save({ ...ride, note: 'Korki' }));
  await assertFails(save({ ...ride, passengerIDs: [] }));
  await assertFails(save({ ...ride, passengerIDs: ['m1', 'm2'] }));
  await assertFails(save({ ...ride, date: 'wczoraj' }));
  await assertFails(save({ ...ride, cena: 10 }));
  await assertSucceeds(deleteDoc(doc(db('bartek'), 'groups/g/rides/r')));
});

test('grupę z przejazdami i kodem usuwa tylko właściciel', async () => {
  const remove = (uid) => {
    const batch = writeBatch(db(uid));
    batch.delete(doc(db(uid), 'groups/g/rides/r'));
    batch.delete(doc(db(uid), `invites/${code}`));
    batch.delete(groupRef(uid));
    return batch.commit();
  };
  await assertFails(remove('bartek'));
  await assertSucceeds(remove('ania'));
});
