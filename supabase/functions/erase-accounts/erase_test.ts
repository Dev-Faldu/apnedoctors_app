import { assertEquals } from 'jsr:@std/assert@1';
import { eraseDue, type EraseStore } from './erase.ts';

const A = '11111111-1111-4111-8111-111111111111';
const B = '22222222-2222-4222-8222-222222222222';

/** Storage and the database, in memory: files by path, accounts erased only once their folder is empty. */
function world(files: string[], due: string[], { failRemoveFor = '' } = {}) {
  const left = new Set(files);
  const erased: string[] = [];
  const store: EraseStore = {
    due: () => Promise.resolve(due),
    list: (folder) => Promise.resolve([...left].filter((p) => p.startsWith(`${folder}/`)).slice(0, 2)),
    remove: (paths) => {
      if (paths.some((p) => p.startsWith(`${failRemoveFor}/`)) && failRemoveFor) {
        return Promise.reject(new Error('storage down'));
      }
      paths.forEach((p) => left.delete(p));
      return Promise.resolve();
    },
    eraseAccounts: () => {
      const gone = due.filter((id) => ![...left].some((p) => p.startsWith(`${id}/`)));
      erased.push(...gone);
      return Promise.resolve(gone.length);
    },
  };
  return { store, left, erased };
}

Deno.test('PR-22 a due partner\'s documents go first, page by page, then the account', async () => {
  const w = world([`${A}/certificate-1.pdf`, `${A}/government_id-2.jpg`, `${A}/selfie-3.jpg`, `${B}/selfie-9.jpg`], [A]);
  const r = await eraseDue(w.store);
  assertEquals(r, { accounts: 1, files: 3, waiting: 0 });
  assertEquals([...w.left], [`${B}/selfie-9.jpg`], 'someone not due keeps theirs');
  assertEquals(w.erased, [A]);
});

Deno.test('PR-22 YOU-20 an account with no files is simply erased', async () => {
  const w = world([], [B]);
  assertEquals(await eraseDue(w.store), { accounts: 1, files: 0, waiting: 0 });
});

Deno.test('PR-22 files that can\'t be removed today: that account waits, never erased without them', async () => {
  const w = world([`${A}/certificate-1.pdf`, `${B}/selfie-9.jpg`], [A, B], { failRemoveFor: A });
  const r = await eraseDue(w.store);
  assertEquals(r, { accounts: 1, files: 1, waiting: 1 });
  assertEquals(w.erased, [B]);
  assertEquals([...w.left], [`${A}/certificate-1.pdf`]);
});

Deno.test('PR-22 nobody due: nothing touched', async () => {
  const w = world([`${A}/certificate-1.pdf`], []);
  assertEquals(await eraseDue(w.store), { accounts: 0, files: 0, waiting: 0 });
  assertEquals(w.left.size, 1);
});

Deno.test('PR-22 only real account ids are folders; nothing outside a person\'s folder is removed', async () => {
  const w = world([`${A}/x.pdf`, 'other/x.pdf'], ['', '..', 'other', A]);
  const r = await eraseDue(w.store);
  assertEquals(r.files, 1);
  assertEquals([...w.left], ['other/x.pdf']);
});
