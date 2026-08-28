// Pure storage, validation, and psql command helpers for the PostgreSQL widget.
// A connection is a user-supplied PostgreSQL URL, which psql receives as one
// argument. URLs can include a password; the UI makes their local storage clear.

function text(value) {
  return String(value === undefined || value === null ? "" : value).trim()
}

function safeText(value) {
  return text(value).replace(/[\u0000-\u001f\u007f]/g, "")
}

function legacyUrl(value) {
  var item = value && typeof value === "object" ? value : {}
  if (!item.database || !item.user) return ""
  var host = safeText(item.host || "localhost")
  var port = Number(item.port || 5432)
  if (!isFinite(port) || port < 1 || port > 65535) port = 5432
  var auth = encodeURIComponent(safeText(item.user)) + "@"
  return "postgresql://" + auth + host + ":" + Math.floor(port) + "/" + encodeURIComponent(safeText(item.database))
}

function normalizeConnection(raw, fallbackId) {
  var value = raw && typeof raw === "object" ? raw : {}
  var url = safeText(value.url)
  if (url === "") url = legacyUrl(value)
  return {
    id: safeText(value.id || fallbackId || ""),
    name: safeText(value.name),
    url: url,
    enabled: value.enabled !== false
  }
}

function parseDocument(raw) {
  var parsed
  try { parsed = JSON.parse(String(raw || "")) } catch (error) { return { connections: [], error: "Could not read connections file" } }
  if (!parsed || !Array.isArray(parsed.connections)) return { connections: [], error: "Connections file has an invalid format" }

  var seen = {}
  var connections = []
  for (var i = 0; i < parsed.connections.length; i++) {
    var connection = normalizeConnection(parsed.connections[i], "connection-" + i)
    if (connection.id === "" || seen[connection.id]) continue
    seen[connection.id] = true
    connections.push(connection)
  }
  return { connections: connections, error: "" }
}

function documentFor(connections) {
  var output = []
  for (var i = 0; i < (connections || []).length; i++) {
    var connection = normalizeConnection(connections[i])
    if (connection.id !== "") output.push(connection)
  }
  return { schemaVersion: 2, connections: output }
}

function validUrl(value) {
  var url = safeText(value)
  // psql accepts both spellings. A host is optional for local socket URLs,
  // but a database path must be present to make the saved target unambiguous.
  return /^postgres(?:ql)?:\/\/[^\s/?#]*(?:\/[^\s?#]+)(?:\?[^\s#]*)?$/i.test(url)
}

function validateConnection(raw) {
  var connection = normalizeConnection(raw)
  if (connection.name === "") return "Name is required"
  if (connection.url === "") return "Connection URL is required"
  if (!validUrl(connection.url)) return "Use a PostgreSQL URL such as postgresql://user@host:5432/database"
  return ""
}

function connectionId(now, random) {
  var stamp = Number(now)
  if (!isFinite(stamp)) stamp = Date.now()
  var suffix = Math.floor(Number(random) * 0x100000000)
  if (!isFinite(suffix)) suffix = Math.floor(Math.random() * 0x100000000)
  return "pg-" + Math.floor(stamp).toString(36) + "-" + Math.max(0, suffix).toString(36)
}

function connectionLabel(connection) {
  var item = normalizeConnection(connection)
  if (item.name !== "") return item.name
  return "PostgreSQL"
}

// Never expose a URL password in the bar or settings list. The edit field
// deliberately keeps the original URL, so a user can change it intentionally.
function redactedUrl(value) {
  return safeText(value).replace(/^(postgres(?:ql)?:\/\/)([^@/?#]*)@/i, "$1")
}

function connectionDetail(connection) {
  return redactedUrl(normalizeConnection(connection).url)
}

function psqlArguments(connection) {
  return ["psql", normalizeConnection(connection).url]
}

if (typeof module !== "undefined") {
  module.exports = {
    validUrl: validUrl,
    normalizeConnection: normalizeConnection,
    parseDocument: parseDocument,
    documentFor: documentFor,
    validateConnection: validateConnection,
    connectionId: connectionId,
    connectionLabel: connectionLabel,
    connectionDetail: connectionDetail,
    redactedUrl: redactedUrl,
    psqlArguments: psqlArguments
  }
}
