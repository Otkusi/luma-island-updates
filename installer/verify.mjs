import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { createRequire } from 'node:module';
import * as asar from '@electron/asar';
import { NtExecutable, NtExecutableResource } from 'pe-library';
const payload = path.resolve(process.argv[2] || 'payload');
const archive = path.join(payload, 'resources', 'app.asar');
const packaged = fs.mkdtempSync(path.join(os.tmpdir(), 'luma-verify-'));
try {
  asar.extractAll(archive, packaged);
  assert.equal(fs.existsSync(path.join(packaged, 'renderer/diorama.js')), false);
  const require = createRequire(path.join(packaged, 'package.json'));
  const {DEFAULTS, validateSettings} = require('./electron/core.cjs');
  const rendererDefaults = require('./renderer/defaults.json');
  const old = {dioramaEnabled: true, dioramaWorld: 'alpine', dioramaAmount: 74, dioramaLight: 'dawn', dioramaMotion: true, dioramaSeed: 4217};
  const appearance = {theme: 'sage', edgeType: 'drawn', constellationEnabled: true};
  const profile = {name: 'Озеро', settings: {...old, ...appearance}};
  for (const world of ['alpine', 'harbor', 'orbit']) {
    const legacy = {...old, ...appearance, dioramaWorld: world, appearanceProfiles: [profile]};
    const migrated = validateSettings(legacy);
    const imported = validateSettings(legacy, validateSettings({theme: 'rose'}));
    for (const result of [migrated, imported]) {
      assert.deepEqual(result.appearanceProfiles, [{name: profile.name, settings: appearance}]);
      for (const [k,v] of Object.entries(appearance)) assert.equal(result[k], v);
      for (const k of Object.keys(old)) assert.ok(!(k in DEFAULTS || k in rendererDefaults || k in result));
    }
  }
  const resources = NtExecutableResource.from(NtExecutable.from(fs.readFileSync(path.join(payload, 'Luma Island.exe'))));
  const integrity = resources.entries.find(e => e.type === 'INTEGRITY' && e.id === 'ELECTRONASAR');
  const [record] = JSON.parse(Buffer.from(integrity.bin).toString());
  assert.equal(record.value, createHash('sha256').update(asar.getRawHeader(archive).headerString).digest('hex'));
  console.log('Verified packaged settings migration, profile import, and Electron ASAR integrity.');
} finally { fs.rmSync(packaged, {recursive:true, force:true}); }
