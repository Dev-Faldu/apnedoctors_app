// The daily erase (docs/product/specs/you.md YOU-20, pro.md PR-22): for each account whose day has come, remove the
// person's uploaded partner documents through the Storage API, then erase the accounts (everything theirs cascades).
// Pure, with the database and Storage passed in, so every path is tested.

/** What the erase needs from the server. */
export interface EraseStore {
  /** Accounts whose day has come (`public.accounts_due_for_erasing`). */
  due(): Promise<string[]>;
  /** Up to a page of file paths in a folder of `pro-docs` (`<id>/<file>`). */
  list(folder: string): Promise<string[]>;
  remove(paths: string[]): Promise<void>;
  /** Erases the due accounts whose files are gone (`public.erase_due_accounts_now`); how many. */
  eraseAccounts(): Promise<number>;
}

/** Counts only: never who. */
export interface EraseResult {
  accounts: number;
  files: number;
  /** Accounts whose files couldn't be removed this time: they wait for tomorrow, never erased without them. */
  waiting: number;
}

const ID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

export async function eraseDue(store: EraseStore, maxRounds = 50): Promise<EraseResult> {
  const ids = await store.due();
  let files = 0;
  let waiting = 0;
  for (const id of ids) {
    if (!ID.test(id)) continue; // a folder name is an account id, nothing else
    try {
      let rounds = 0;
      for (;;) {
        const paths = (await store.list(id)).filter((p) => p.startsWith(`${id}/`));
        if (paths.length === 0) break;
        if (++rounds > maxRounds) throw new Error('too many files');
        await store.remove(paths);
        files += paths.length;
      }
    } catch {
      waiting++;
    }
  }
  const accounts = ids.length === 0 ? 0 : await store.eraseAccounts();
  return { accounts, files, waiting };
}

/** Files queued to go on their own (`public.files_due_for_erasing`): a partner's selfie once a person has decided. */
export interface QueuedStore {
  queued(): Promise<{ bucket: string; path: string }[]>;
  remove(bucket: string, paths: string[]): Promise<void>;
  /** Marks one gone (`public.file_erased`). */
  erased(bucket: string, path: string): Promise<void>;
}

const BUCKETS = new Set(['pro-docs', 'records']);

/** Removes the queued files bucket by bucket; one that can't be removed stays queued for tomorrow. Counts only. */
export async function eraseQueued(store: QueuedStore): Promise<{ removed: number; waiting: number }> {
  const files = (await store.queued()).filter(
    (f) => BUCKETS.has(f.bucket) && ID.test(f.path.split('/')[0] ?? '') && !f.path.includes('..'),
  );
  let removed = 0;
  let waiting = 0;
  for (const bucket of BUCKETS) {
    const paths = files.filter((f) => f.bucket === bucket).map((f) => f.path);
    if (paths.length === 0) continue;
    try {
      await store.remove(bucket, paths);
    } catch {
      waiting += paths.length;
      continue;
    }
    for (const path of paths) {
      await store.erased(bucket, path);
      removed++;
    }
  }
  return { removed, waiting };
}
