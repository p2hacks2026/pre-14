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
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  orderBy,
  query,
  runTransaction,
  serverTimestamp,
  setDoc,
  updateDoc,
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
  postedAt: new Date('2026-01-02T00:00:00Z'),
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
    });
    await uploadBytes(ref(context.storage(), photoPath), imageBytes, {
      contentType: 'image/jpeg',
    });
  });
});

describe('album Firestore access', () => {
  it('allows a signed-in user to check that a not-yet-created album is absent', async () => {
    const db = testEnvironment.authenticatedContext('member-a').firestore();
    await assertSucceeds(getDoc(doc(db, 'albums', 'not-created-yet')));
  });

  it('allows both members to read the album and photos', async () => {
    for (const uid of albumData.memberUIDs) {
      const db = testEnvironment.authenticatedContext(uid).firestore();
      await assertSucceeds(getDoc(doc(db, 'albums', albumId)));
      await assertSucceeds(getDocs(collection(db, 'albums', albumId, 'photos')));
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

  it('allows members to create photos and add only their own good point', async () => {
    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const newPhotoID = '00000000-0000-0000-0000-000000000002';
    const newPhotoPath = `albums/${albumId}/photos/${newPhotoID}.jpg`;
    const memberPhotoData = {
      ...photoData,
      imagePath: newPhotoPath,
      postedAt: serverTimestamp(),
      goodPoints: { 'member-a': 'やさしい' },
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
      updateDoc(doc(memberDb, 'albums', albumId, 'photos', photoId), {
        goodPoints: { 'member-a': '聞き上手' },
      }),
    );
    await assertFails(
      updateDoc(doc(memberDb, 'albums', albumId, 'photos', photoId), {
        goodPoints: { 'member-a': 'やさしい' },
      }),
    );
    await assertFails(
      updateDoc(doc(memberDb, 'albums', albumId, 'photos', photoId), {
        goodPoints: { 'member-a': 'あ'.repeat(13) },
      }),
    );

    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertFails(
      setDoc(
        doc(outsiderDb, 'albums', albumId, 'photos', 'outsider-photo'),
        {
          ...memberPhotoData,
          imagePath: `albums/${albumId}/photos/outsider-photo.jpg`,
          postedByUID: 'outsider',
        },
      ),
    );
    await assertFails(updateDoc(
      doc(outsiderDb, 'albums', albumId, 'photos', photoId),
      { goodPoints: { outsider: 'やさしい' } },
    ));
  });

  it('updates metAt to the first photo capture time, but not on later album edits', async () => {
    const db = testEnvironment.authenticatedContext('member-a').firestore();
    const newPhotoID = '00000000-0000-0000-0000-000000000007';
    const capturedAt = new Date('2026-02-03T04:05:06Z');
    const newPhotoPath = `albums/${albumId}/photos/${newPhotoID}.jpg`;

    await assertSucceeds(
      runTransaction(db, async (transaction) => {
        transaction.update(doc(db, 'albums', albumId), {
          firstPhotoID: newPhotoID,
          metAt: capturedAt,
          lastUpdatedAt: serverTimestamp(),
        });
        transaction.set(doc(db, 'albums', albumId, 'photos', newPhotoID), {
          imagePath: newPhotoPath,
          capturedAt,
          postedAt: serverTimestamp(),
          postedByUID: 'member-a',
          isFirstMeeting: true,
          goodPoints: {},
        });
      }),
    );

    await assertFails(
      runTransaction(db, async (transaction) => {
        transaction.update(doc(db, 'albums', albumId), {
          metAt: new Date('2026-02-04T04:05:06Z'),
          lastUpdatedAt: serverTimestamp(),
        });
      }),
    );
  });

  it('validates photo image path and good point length', async () => {
    const db = testEnvironment.authenticatedContext('member-a').firestore();
    const validID = '00000000-0000-0000-0000-000000000008';
    const validPath = `albums/${albumId}/photos/${validID}.jpg`;

    await assertSucceeds(
      runTransaction(db, async (transaction) => {
        transaction.update(doc(db, 'albums', albumId), {
          lastUpdatedAt: serverTimestamp(),
        });
        transaction.set(doc(db, 'albums', albumId, 'photos', validID), {
          ...photoData,
          imagePath: validPath,
          postedAt: serverTimestamp(),
          goodPoints: { 'member-a': 'あ'.repeat(12) },
        });
      }),
    );

    const goodPointID = '00000000-0000-0000-0000-000000000020';
    await assertSucceeds(
      runTransaction(db, async (transaction) => {
        transaction.update(doc(db, 'albums', albumId), {
          lastUpdatedAt: serverTimestamp(),
        });
        transaction.set(doc(db, 'albums', albumId, 'photos', goodPointID), {
          ...photoData,
          imagePath: `albums/${albumId}/photos/${goodPointID}.jpg`,
          postedAt: serverTimestamp(),
          goodPoints: { 'member-a': 'あ'.repeat(12) },
        });
      }),
    );

    const invalidCases = [
      {
        id: '00000000-0000-0000-0000-000000000021',
        goodPoints: { 'member-b': 'やさしい' },
      },
      {
        id: '00000000-0000-0000-0000-000000000022',
        goodPoints: { 'member-a': 'あ'.repeat(13) },
      },
      {
        id: '00000000-0000-0000-0000-000000000023',
        goodPoints: { 'member-a': '' },
      },
      {
        id: '00000000-0000-0000-0000-000000000009',
        imagePath: `albums/${albumId}/other/00000000-0000-0000-0000-000000000009.jpg`,
      },
      {
        id: '00000000-0000-0000-0000-000000000010',
        goodPoints: { 'member-a': '' },
      },
      {
        id: '00000000-0000-0000-0000-000000000011',
        goodPoints: { 'member-a': 'あ'.repeat(13) },
      },
    ];

    for (const { id, ...fields } of invalidCases) {
      await assertFails(
        runTransaction(db, async (transaction) => {
          transaction.update(doc(db, 'albums', albumId), {
            lastUpdatedAt: serverTimestamp(),
          });
          transaction.set(doc(db, 'albums', albumId, 'photos', id), {
            ...photoData,
            imagePath: fields.imagePath ?? `albums/${albumId}/photos/${id}.jpg`,
            postedAt: serverTimestamp(),
            ...fields,
          });
        }),
      );
    }
  });
});

describe('goodPoints update on an existing photo', () => {
  const photoRef = (uid) =>
    doc(testEnvironment.authenticatedContext(uid).firestore(), 'albums', albumId, 'photos', photoId);

  it('lets both members add their own word to a legacy photo without goodPoints', async () => {
    await assertSucceeds(updateDoc(photoRef('member-a'), { 'goodPoints.member-a': 'やさしい' }));
    await assertSucceeds(updateDoc(photoRef('member-b'), { 'goodPoints.member-b': 'おもしろい' }));
    await assertFails(updateDoc(photoRef('member-a'), { 'goodPoints.member-a': 'かきなおし' }));
  });

  it('rejects other keys, other members, outsiders, and bad lengths', async () => {
    await assertFails(updateDoc(photoRef('member-a'), { 'goodPoints.member-b': 'やさしい' }));
    await assertFails(updateDoc(photoRef('member-a'), { 'goodPoints.member-a': '' }));
    await assertFails(updateDoc(photoRef('member-a'), { 'goodPoints.member-a': 'あ'.repeat(13) }));
    await assertFails(updateDoc(photoRef('member-a'), { 'goodPoints.member-a': 'やさしい', caption: 'x' }));
    await assertFails(updateDoc(photoRef('outsider'), { 'goodPoints.outsider': 'やさしい' }));
  });
});

describe('receivedWords on a profile', () => {
  const wordID = `${albumId}_${photoId}`;
  const wordRef = (context, toUID) =>
    doc(context.firestore(), 'users', toUID, 'receivedWords', wordID);
  const wordData = (fromUID, word = 'やさしい') => ({
    word,
    fromUID,
    createdAt: serverTimestamp(),
  });

  beforeEach(async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await updateDoc(doc(context.firestore(), 'albums', albumId, 'photos', photoId), {
        'goodPoints.member-a': 'やさしい',
      });
    });
  });

  it('lets the writer publish the same word to the other member once', async () => {
    const a = testEnvironment.authenticatedContext('member-a');
    await assertSucceeds(setDoc(wordRef(a, 'member-b'), wordData('member-a')));
    await assertFails(setDoc(wordRef(a, 'member-b'), wordData('member-a')));
  });

  it('rejects a word that differs from the photo, spoofed writers, and self gifts', async () => {
    const a = testEnvironment.authenticatedContext('member-a');
    await assertFails(setDoc(wordRef(a, 'member-b'), wordData('member-a', 'ちがう言葉')));
    await assertFails(setDoc(wordRef(a, 'member-b'), wordData('member-b')));
    await assertFails(setDoc(wordRef(a, 'member-a'), wordData('member-a')));
    await assertFails(setDoc(wordRef(a, 'member-b'), { ...wordData('member-a'), extra: 1 }));
    await assertFails(
      setDoc(wordRef(a, 'member-b'), { ...wordData('member-a'), createdAt: new Date('2020-01-01') }),
    );
  });

  it('rejects outsiders and recipients who are not in the album', async () => {
    const a = testEnvironment.authenticatedContext('member-a');
    const outsider = testEnvironment.authenticatedContext('outsider');
    await assertFails(setDoc(wordRef(a, 'outsider'), wordData('member-a')));
    await assertFails(setDoc(wordRef(outsider, 'member-b'), wordData('outsider')));
  });

  it('is readable by any signed-in user but never editable', async () => {
    const a = testEnvironment.authenticatedContext('member-a');
    await assertSucceeds(setDoc(wordRef(a, 'member-b'), wordData('member-a')));
    const other = testEnvironment.authenticatedContext('someone-else');
    await assertSucceeds(getDocs(collection(other.firestore(), 'users', 'member-b', 'receivedWords')));
    await assertFails(updateDoc(wordRef(a, 'member-b'), { word: 'かえた' }));
    const anonymous = testEnvironment.unauthenticatedContext();
    await assertFails(getDocs(collection(anonymous.firestore(), 'users', 'member-b', 'receivedWords')));
  });
});

describe('withdrawing a published word', () => {
  const wordID = `${albumId}_${photoId}`;
  const wordRef = (context, toUID) =>
    doc(context.firestore(), 'users', toUID, 'receivedWords', wordID);

  beforeEach(async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await setDoc(wordRef(context, 'member-b'), {
        word: 'やさしい',
        fromUID: 'member-a',
        createdAt: new Date('2026-01-02T00:00:00Z'),
      });
    });
  });

  it('lets only the writer delete the word', async () => {
    await assertFails(deleteDoc(wordRef(testEnvironment.authenticatedContext('member-b'), 'member-b')));
    await assertFails(deleteDoc(wordRef(testEnvironment.authenticatedContext('outsider'), 'member-b')));
    await assertFails(deleteDoc(wordRef(testEnvironment.unauthenticatedContext(), 'member-b')));
    await assertSucceeds(deleteDoc(wordRef(testEnvironment.authenticatedContext('member-a'), 'member-b')));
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
  it('allows signed-in users to view profiles and public ID mappings', async () => {
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      const db = context.firestore();
      await setDoc(doc(db, 'users', 'member-a'), {
        name: 'Member A',
        publicID: 'Member-A',
      });
      await setDoc(doc(db, 'publicIDs', 'member-a'), { uid: 'member-a' });
    });

    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const outsiderDb = testEnvironment.authenticatedContext('outsider').firestore();
    await assertSucceeds(getDoc(doc(memberDb, 'users', 'member-a')));
    await assertSucceeds(getDoc(doc(outsiderDb, 'users', 'member-a')));
    await assertSucceeds(getDoc(doc(outsiderDb, 'publicIDs', 'member-a')));
    await assertFails(getDocs(collection(outsiderDb, 'publicIDs')));
  });

  it('requires an atomic profile and public ID mapping when claiming an ID', async () => {
    const memberDb = testEnvironment.authenticatedContext('member-a').firestore();
    const profile = doc(memberDb, 'users', 'member-a');
    const publicID = doc(memberDb, 'publicIDs', 'member-a');

    await assertFails(
      setDoc(doc(memberDb, 'publicIDs', 'bad!'), { uid: 'member-a' }),
    );
    await assertFails(
      runTransaction(memberDb, async (transaction) => {
        transaction.set(doc(memberDb, 'publicIDs', 'reserved-value'), { uid: 'member-a' });
        transaction.set(profile, {
          name: 'Member A',
          publicID: '__reserved__',
        });
      }),
    );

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
          publicID: 'Member-A',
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

describe('invite and icon access', () => {
  it('allows invite creation, token reads, and a single recipient acceptance', async () => {
    const inviterDb = testEnvironment.authenticatedContext('member-a').firestore();
    const recipientDb = testEnvironment.authenticatedContext('member-b').firestore();
    const otherDb = testEnvironment.authenticatedContext('outsider').firestore();
    const invite = doc(inviterDb, 'invites', 'sample-token');

    await assertSucceeds(
      setDoc(invite, {
        inviterUID: 'member-a',
        createdAt: serverTimestamp(),
        expiresAt: new Date('2027-01-01T00:00:00Z'),
        usedByUID: null,
      }),
    );
    await assertSucceeds(getDoc(doc(recipientDb, 'invites', 'sample-token')));
    await assertFails(getDocs(collection(recipientDb, 'invites')));

    await assertSucceeds(
      runTransaction(recipientDb, async (transaction) => {
        const reference = doc(recipientDb, 'invites', 'sample-token');
        const snapshot = await transaction.get(reference);
        assert.equal(snapshot.data()?.usedByUID, null);
        transaction.update(reference, {
          usedByUID: 'member-b',
          usedAt: serverTimestamp(),
        });
      }),
    );
    await assertFails(
      runTransaction(otherDb, async (transaction) => {
        const reference = doc(otherDb, 'invites', 'sample-token');
        transaction.update(reference, {
          usedByUID: 'outsider',
          usedAt: serverTimestamp(),
        });
      }),
    );
  });

  it('allows signed-in users to read icons and only owners to upload them', async () => {
    const iconPath = 'users/member-a/icon.jpg';
    await testEnvironment.withSecurityRulesDisabled(async (context) => {
      await uploadBytes(ref(context.storage(), iconPath), imageBytes, {
        contentType: 'image/jpeg',
      });
    });

    const outsiderStorage = testEnvironment.authenticatedContext('outsider').storage();
    await assertSucceeds(getBytes(ref(outsiderStorage, iconPath)));

    const ownerStorage = testEnvironment.authenticatedContext('member-a').storage();
    await assertSucceeds(
      uploadBytes(ref(ownerStorage, iconPath), imageBytes, { contentType: 'image/jpeg' }),
    );
    await assertFails(
      uploadBytes(ref(outsiderStorage, iconPath), imageBytes, { contentType: 'image/jpeg' }),
    );
  });
});
