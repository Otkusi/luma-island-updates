import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import * as asar from '@electron/asar';
import { NtExecutable, NtExecutableResource } from 'pe-library';
import { Resource } from 'resedit';

// The caller supplies the extracted, checksum-verified 1.8.1 release.
const payload = path.resolve(process.argv[2] || 'payload');
const archive = path.join(payload, 'resources', 'app.asar');
const launcher = path.join(payload, 'Luma Island.exe');
const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'luma-package-'));
const hashHeader = filename => createHash('sha256').update(asar.getRawHeader(filename).headerString).digest('hex');
try {
  const previousHash = hashHeader(archive);
  const source = path.join(scratch, 'source');
  asar.extractAll(archive, source);
  const patch = fileURLToPath(new URL('./changes.patch', import.meta.url));
  execFileSync('git', ['init', '-q'], {cwd: scratch});
  execFileSync('git', ['-c', 'core.autocrlf=false', 'apply', '--whitespace=nowarn', '--directory=source', patch], {cwd: scratch});
  assert.equal(JSON.parse(fs.readFileSync(path.join(source, 'package.json'))).version, '1.8.2');
  const updated = path.join(scratch, 'app.asar');
  await asar.createPackage(source, updated);
  const exe = NtExecutable.from(fs.readFileSync(launcher));
  const resources = NtExecutableResource.from(exe);
  const integrity = resources.entries.find(e => e.type === 'INTEGRITY' && e.id === 'ELECTRONASAR');
  const metadata = JSON.parse(Buffer.from(integrity.bin).toString('utf8'));
  const app = metadata.find(item => item.file === 'resources\\app.asar');
  assert.equal(app.alg, 'SHA256');
  assert.equal(app.value, previousHash);
  app.value = hashHeader(updated);
  integrity.bin = Uint8Array.from(Buffer.from(JSON.stringify(metadata))).buffer;
  const [version] = Resource.VersionInfo.fromEntries(resources.entries);
  for (const language of version.getAllLanguagesForStringValues()) {
    version.setProductVersion(1, 8, 2, 0, language.lang);
    version.setFileVersion(1, 8, 2, 0, language.lang);
    version.setStringValue(language, 'FileVersion', '1.8.2');
  }
  version.outputToResourceEntries(resources.entries);
  resources.outputResource(exe);
  fs.writeFileSync(launcher, Buffer.from(exe.generate()));
  fs.copyFileSync(updated, archive);
} finally {
  fs.rmSync(scratch, {recursive: true, force: true});
}
