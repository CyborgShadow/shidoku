// Copies the web game into www/, the folder the Capacitor (iOS/Android) and
// Electron (Steam) builds package. The repo root stays the GitHub Pages site.
import {cpSync, mkdirSync, rmSync} from 'node:fs';
import {dirname, join} from 'node:path';
import {fileURLToPath} from 'node:url';

const root = join(dirname(fileURLToPath(import.meta.url)), '..');
const out = join(root, 'www');
const files = ['index.html', 'manifest.webmanifest', 'icon-180.png', 'icon-192.png', 'icon-512.png'];

rmSync(out, {recursive: true, force: true});
mkdirSync(out);
for (const f of files) cpSync(join(root, f), join(out, f));
// sw.js is left out on purpose: store builds update through their store, not a service worker.
console.log(`Copied ${files.length} files to www/`);
