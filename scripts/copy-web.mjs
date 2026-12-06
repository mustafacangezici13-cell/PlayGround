import { cp, mkdir, rm } from 'node:fs/promises';

await rm('www', { recursive: true, force: true });
await mkdir('www', { recursive: true });
await mkdir('dist', { recursive: true });
await cp('index.html', 'www/index.html');
await cp('index.html', 'dist/index.html');
