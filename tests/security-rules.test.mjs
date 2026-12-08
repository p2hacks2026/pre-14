import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  where,
} from 'firebase/firestore';
import {
  deleteObject,
  getBytes,
  ref,
  uploadBytes,
} from 'firebase/storage';

const projectId = 'demo-pre14';
const albumId = 'album-for-two-members';
const photoId = '00000000-0000-0000-0000-000000000001';
const photoPath = `albums/${albumId}/photos/${photoId}.jpg`;
const imageBytes = new Uint8Array([0xff, 0xd8, 0xff, 0xd9]);
const albumData = {
  memberUIDs: ['member-a', 'member-b'],
  metAt: new Date('2026-01-01T00:00:00Z'),
  firstPhotoID: null,
  lastUpdatedAt: new Date('2026-01-02T00:00:00Z'),
};
const photoData = {
  imagePath: photoPath,
  capturedAt: new Date('2026-01-01T00:00:00Z'),
  postedAt: serverTimestamp(),
  postedByUID: 'member-a',
  isFirstMeeting: true,
};

let testEnvironment;

before(async () => {
  const [firestoreRules, storageRules] = await Promise.all([
    readFile(new URL('../firestore.rules', import.meta.url), 'utf8'),
    readFile(new URL('../storage.rules', import.meta.url), 'utf8'),
  ]);
  testEnvironment = await initializeTestEnvironment({
    projectId,
    firestore: {
      host: '127.0.0.1',
      port: 8080,
      rules: firestoreRules,
    },
    storage: {
      host: '127.0.0.1',
      port: 9199,
      rules: storageRules,
    },
  });
});

after(async () => {
  await testEnvironment?.cleanup();
});

beforeEach(async () => {
  await testEnvironment.clearFirestore();
  await testEnvironment.clearStorage();

  await testEnvironment.withSecurityRulesDisabled(async (context) => {
    const db = context.firestore();
    await setDoc(doc(db, 'albums', albumId), albumData);
    await setDoc(doc(db, 'albums', albumId, 'photos', photoId), {
      ...photoData,
      postedAt: new Date('2026-01-02T00:00:00Z'),
    });
    await setDoc(
      doc(db, 'albums', albumId, 'photos', photoId, 'comments', 'comment-one'),
      {
        postedByUID: 'member-a',
        text: 'Hello',
        postedAt: new Date('2026-01-03T00:00:00Z'),
      },
    );
    await uploadBytes(ref(context.storage(), photoPath), imageBytes, {
      contentType: 'image/jpeg',
    });
  });
});

describe('album Firestore access', () => {
  it('allows both members to read the album, photos, and comments', async () => {
    for (const uid of albumData.memberUIDs) {
      const db = testEnvironment.authenticatedContext(uid).firestore();
      await assertSucceeds(getDoc(doc(db, 'albums', albumId)));
      await assertSucceeds(getDocs(collection(db, 'albums', albumId, 'photos')));
      await assertSucceeds(
        getDocs(collection(db, 'albums', albumId, 'photos', photoId, 'comments')),
      );
    }
  });

  it('allows member-only album queries and prevents outsiders from seeing albums', async () => {
    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const memberAlbums = query(
      collection(memberDb, 'albums'),
      where('memberUIDs', 'array-contains', 'member-a'),
      orderBy('lastUpdatedAt', 'desc'),
    );
    const memberResults = await assertSucceeds(getDocs(memberAlbums));
    assert.equal(memberResults.size, 1);

    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertFails(getDoc(doc(outsiderDb, 'albums', albumId)));
    await assertFails(getDocs(collection(outsiderDb, 'albums', albumId, 'photos')));
    await assertFails(
      getDocs(collection(outsiderDb, 'albums', albumId, 'photos', photoId, 'comments')),
    );

    const outsiderAlbums = query(
      collection(outsiderDb, 'albums'),
      where('memberUIDs', 'array-contains', 'outsider'),
      orderBy('lastUpdatedAt', 'desc'),
    );
    const outsiderResults = await assertSucceeds(getDocs(outsiderAlbums));
    assert.equal(outsiderResults.size, 0);

    const unauthenticatedDb = testEnvironment.unauthenticatedContext().firestore();
    await assertFails(getDoc(doc(unauthenticatedDb, 'albums', albumId)));
  });

  it('allows members to create photos and comments but rejects outsider writes', async () => {
    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const newPhotoID = '00000000-0000-0000-0000-000000000002';
    const newPhotoPath = `albums/${albumId}/photos/${newPhotoID}.jpg`;
    const memberPhotoData = {
      ...photoData,
      imagePath: newPhotoPath,
      postedAt: serverTimestamp(),
    };

    await assertSucceeds(
      runTransaction(memberDb, async (transaction) => {
        transaction.update(doc(memberDb, 'albums', albumId), {
          lastUpdatedAt: serverTimestamp(),
        });
        transaction.set(
          doc(memberDb, 'albums', albumId, 'photos', newPhotoID),
          memberPhotoData,
        );
      }),
    );
    await assertSucceeds(
      setDoc(
        doc(memberDb, 'albums', albumId, 'photos', photoId, 'comments', 'member-comment'),
        {
          postedByUID: 'member-a',
          text: 'A new comment',
          postedAt: serverTimestamp(),
        },
      ),
    );

    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertFails(
      setDoc(
        doc(outsiderDb, 'albums', albumId, 'photos', 'outsider-photo'),
        {
          ...memberPhotoData,
          imagePath: `albums/${albumId}/photos/outsider-photo.jpg`,
          postedByUID: 'outsider',
          postedAt: serverTimestamp(),
        },
      ),
    );
    await assertFails(
      setDoc(
        doc(outsiderDb, 'albums', albumId, 'photos', photoId, 'comments', 'outsider-comment'),
        {
          postedByUID: 'outsider',
          text: 'Should be rejected',
          postedAt: serverTimestamp(),
        },
      ),
    );
  });
});

describe('album Storage access', () => {
  it('allows both members to read, upload, and delete album photos', async () => {
    for (const uid of albumData.memberUIDs) {
      const storage = testEnvironment.authenticatedContext(uid).storage();
      await assertSucceeds(getBytes(ref(storage, photoPath)));
    }

    const memberStorage = testEnvironment.authenticatedContext('member-b').storage();
    const newPhotoPath = `albums/${albumId}/photos/00000000-0000-0000-0000-000000000003.jpg`;
    await assertSucceeds(
      uploadBytes(ref(memberStorage, newPhotoPath), imageBytes, { contentType: 'image/jpeg' }),
    );
    await assertSucceeds(deleteObject(ref(memberStorage, newPhotoPath)));
  });

  it('rejects outsider and unauthenticated photo reads and writes', async () => {
    const outsiderStorage = testEnvironment.authenticatedContext('outsider').storage();
    await assertFails(getBytes(ref(outsiderStorage, photoPath)));
    await assertFails(
      uploadBytes(
        ref(outsiderStorage, `albums/${albumId}/photos/00000000-0000-0000-0000-000000000004.jpg`),
        imageBytes,
        { contentType: 'image/jpeg' },
      ),
    );
    await assertFails(deleteObject(ref(outsiderStorage, photoPath)));

    const unauthenticatedStorage = testEnvironment.unauthenticatedContext().storage();
    await assertFails(getBytes(ref(unauthenticatedStorage, photoPath)));
  });

  it('rejects non-JPEG and oversized uploads from a member', async () => {
    const memberStorage = testEnvironment.authenticatedContext('member-a').storage();
    const invalidTypePath = `albums/${albumId}/photos/00000000-0000-0000-0000-000000000005.jpg`;
    await assertFails(
      uploadBytes(ref(memberStorage, invalidTypePath), imageBytes, { contentType: 'image/png' }),
    );
    const oversizedPath = `albums/${albumId}/photos/00000000-0000-0000-0000-000000000006.jpg`;
    await assertFails(
      uploadBytes(
        ref(memberStorage, oversizedPath),
        new Uint8Array(10 * 1024 * 1024 + 1),
        { contentType: 'image/jpeg' },
      ),
    );
  });
});

describe('user profile access', () => {
  it('allows users to access only their own profile and public ID mapping', async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'users', 'member-a'), {
        name: 'Member A',
        publicID: 'member-a',
      });
      await setDoc(doc(db, 'publicIDs', 'member-a'), { uid: 'member-a' });
    });

    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertSucceeds(getDoc(doc(memberDb, 'users', 'member-a')));
    await assertFails(getDoc(doc(outsiderDb, 'users', 'member-a')));
    await assertSucceeds(getDoc(doc(outsiderDb, 'publicIDs', 'member-a')));
    await assertFails(getDocs(collection(outsiderDb, 'publicIDs')));
  });

  it('requires an atomic profile and public ID mapping when claiming an ID', async () => {
    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const profile = doc(memberDb, 'users', 'member-a');
    const publicID = doc(memberDb, 'publicIDs', 'member-a');

    await assertFails(
      setDoc(profile, {
        name: 'Member A',
        publicID: 'member-a',
      }),
    );

    await assertSucceeds(
      runTransaction(memberDb, async (transaction) => {
        transaction.set(publicID, { uid: 'member-a' });
        transaction.set(profile, {
          name: 'Member A',
          publicID: 'member-a',
        });
      }),
    );

    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertFails(
      runTransaction(outsiderDb, async (transaction) => {
        transaction.set(doc(outsiderDb, 'publicIDs', 'member-a'), { uid: 'outsider' });
        transaction.set(doc(outsiderDb, 'users', 'outsider'), {
          name: 'Outsider',
          publicID: 'member-a',
        });
      }),
    );
  });
});
