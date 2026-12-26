// [FICTIONAL] Offline game geometry reduction. Uses the project's pinned
// meshoptimizer distribution, including its original license.
import fs from 'node:fs';
const { MeshoptSimplifier: meshopt } = await import(process.argv[2]);
await meshopt.ready;
const input = fs.readFileSync(0);
const count = input.readUInt32LE();
const budget = input.readUInt32LE(4);
const sloppy = input.readUInt32LE(8);
const error = input.readFloatLE(12);
const xyz = new Float32Array(input.buffer, input.byteOffset + 16, count * 3);
const attrs = new Float32Array(input.buffer, xyz.byteOffset + xyz.byteLength, count * 5);
const idx = new Uint32Array(input.buffer, attrs.byteOffset + attrs.byteLength,
    (input.byteLength - 16 - xyz.byteLength - attrs.byteLength) / 4);
const [mesh] = sloppy ?
    meshopt.simplifySloppy(idx, xyz, 3, null, budget, error) :
    meshopt.simplifyWithAttributes(idx, xyz, 3, attrs, 5, [.036,.036,.036,.087,.087],
        null, budget, error, ['Permissive', 'Prune']);
process.stdout.write(new Uint8Array(mesh.buffer, mesh.byteOffset, mesh.byteLength));
