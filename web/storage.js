// Keep the original IndexedDB schema. Check revisions inside the same write transaction.
window.diaryStorage = (() => {
  let db, revision = 0;
  async function load() {
    db = await new Promise((resolve, reject) => {
      const req = indexedDB.open('bluediary', 1);
      req.onupgradeneeded = () => req.result.createObjectStore('diary');
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error);
    });
    return new Promise((resolve, reject) => {
      const req = db.transaction('diary').objectStore('diary').get('local');
      req.onsuccess = () => {
        revision = req.result?.revision || 0;
        resolve(JSON.stringify(req.result?.data ?? null));
      };
      req.onerror = () => reject(req.error);
    });
  }
  async function save(json) {
    const data = JSON.parse(json);
    return new Promise((resolve, reject) => {
      const tx = db.transaction('diary', 'readwrite');
      const table = tx.objectStore('diary');
      const req = table.get('local');
      req.onsuccess = () => {
        if ((req.result?.revision || 0) !== revision) return tx.abort();
        table.put({data, revision: revision + 1}, 'local');
      };
      tx.oncomplete = () => { revision++; resolve(true); };
      tx.onabort = () => reject(tx.error || new Error('stale'));
    });
  }
  return {load, save};
})();
