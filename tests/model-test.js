#!/usr/bin/env node
const assert = require('node:assert/strict')
const Model = require('../Model.js')

const base = {
  id: 'development',
  name: 'Development database',
  url: 'postgresql://postgres:secret@db.example.com:5432/app?sslmode=require',
  enabled: true
}

assert.equal(Model.validateConnection(base), '')
assert.equal(Model.validateConnection({ ...base, name: '' }), 'Name is required')
assert.equal(Model.validateConnection({ ...base, url: '' }), 'Connection URL is required')
assert.match(Model.validateConnection({ ...base, url: 'https://example.com' }), /^Use a PostgreSQL URL/)

const parsed = Model.parseDocument(JSON.stringify({
  schemaVersion: 2,
  connections: [base, { ...base }, { ...base, id: 'disabled', enabled: false }]
}))
assert.equal(parsed.error, '')
assert.equal(parsed.connections.length, 2)
assert.equal(parsed.connections[1].enabled, false)
assert.equal(parsed.connections[0].url, base.url)

assert.equal(Model.parseDocument('{invalid').error, 'Could not read connections file')
assert.deepEqual(Model.documentFor(parsed.connections).connections, parsed.connections)
assert.equal(Model.connectionDetail(base), 'postgresql://db.example.com:5432/app?sslmode=require')
assert.deepEqual(Model.psqlArguments(base), ['psql', base.url])

const legacy = Model.normalizeConnection({
  id: 'legacy', name: 'Legacy', host: 'localhost', port: 5432, database: 'app', user: 'postgres'
})
assert.equal(legacy.url, 'postgresql://postgres@localhost:5432/app')

console.log('postgres-connections Model.js tests passed')
