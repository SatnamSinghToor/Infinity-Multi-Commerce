#!/usr/bin/env node
/*
 * Push the JSONL files from tools/pg_to_firestore.py into Firestore.
 *
 *   export GOOGLE_APPLICATION_CREDENTIALS=/path/to/service-account.json
 *   node firebase/import.js firestore_import --dry-run
 *   node firebase/import.js firestore_import
 *
 * Requires `npm i firebase-admin` (a service account is created in
 * Firebase console -> Project settings -> Service accounts). Writes are
 * batched at 400 documents and use merge:true, so re-running only touches the
 * fields the export produced. Keys ending in `At` become Firestore Timestamps.
 */
const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');

admin.initializeApp({ credential: admin.credential.applicationDefault() });
const db = admin.firestore();

const sourceDir = process.argv[2];
const dryRun = process.argv.includes('--dry-run');

if (!sourceDir || !fs.existsSync(sourceDir)) {
  console.error('usage: node firebase/import.js <dir> [--dry-run]');
  process.exit(2);
}

function convert(value) {
  if (Array.isArray(value)) return value.map(convert);
  if (value && typeof value === 'object') {
    const out = {};
    for (const [key, inner] of Object.entries(value)) out[key] = convert(inner);
    return out;
  }
  if (typeof value === 'string' && value.length >= 10) {
    const parsed = Date.parse(value);
    if (!Number.isNaN(parsed) && /^\d{4}-\d{2}-\d{2}[T ]/.test(value)) {
      return admin.firestore.Timestamp.fromDate(new Date(parsed));
    }
  }
  return value;
}

async function importFile(file) {
  const collection = path.basename(file, '.jsonl');
  if (collection.startsWith('_')) return;
  const lines = fs
    .readFileSync(file, 'utf8')
    .split('\n')
    .filter((line) => line.trim().length > 0);
  console.log(`${collection}: ${lines.length} documents`);
  if (dryRun) return;

  const chunkSize = 400;
  for (let start = 0; start < lines.length; start += chunkSize) {
    const batch = db.batch();
    for (const line of lines.slice(start, start + chunkSize)) {
      const { id, data } = JSON.parse(line);
      batch.set(db.collection(collection).doc(id), convert(data), { merge: true });
    }
    await batch.commit();
    console.log(`  committed ${Math.min(start + chunkSize, lines.length)}/${lines.length}`);
  }
}

(async () => {
  const files = fs
    .readdirSync(sourceDir)
    .filter((name) => name.endsWith('.jsonl'))
    .map((name) => path.join(sourceDir, name));
  if (files.length === 0) {
    console.error(`no .jsonl files in ${sourceDir}`);
    process.exit(1);
  }
  for (const file of files) await importFile(file);
  console.log(dryRun ? 'dry run: nothing written' : 'done');
})().catch((error) => {
  console.error(error);
  process.exit(1);
});
