// Synthetic geometry only. The application treats this result as untrusted intent.
import {resolveDrop} from './vendor/pb_drop.js'
import assert from 'node:assert/strict'
const lookup = {
  rectOf: () => ({top: 0, height: 100}), styleOf: () => ({}),
  parentOf: () => null, childrenOf: () => ['body', 'title'],
  idOf: k => k, accepts: k => k === 'root', nests: () => false
}
const {parent_id, anchor_id, anchor_before} = resolveDrop({x: 10, y: 12}, 'body', lookup)
assert.deepEqual([parent_id, anchor_id, anchor_before], ['root', 'body', true])
console.log(JSON.stringify({parent_id, anchor_id, anchor_before, id: 'title'}))
