// Storage, URL conversion, validation, and psql command helpers.
// Connections are stored as PostgreSQL URLs; the params editor is a convenient
// view over the same URL rather than a second configuration format.

var SSL_MODES = ["none", "allow", "prefer", "require", "verify-ca", "verify-full"]

function text(value) {
  return String(value === undefined || value === null ? "" : value).trim()
}

function safeText(value) {
  return text(value).replace(/[\u0000-\u001f\u007f]/g, "")
}

function decode(value) {
  try { return decodeURIComponent(String(value || "").replace(/\+/g, "%20")) } catch (error) { return String(value || "") }
}

function encode(value) {
  return encodeURIComponent(safeText(value))
}

function queryValues(query) {
  var values = {}
  var pairs = String(query || "").split("&")
  for (var i = 0; i < pairs.length; i++) {
    var split = pairs[i].indexOf("=")
    var key = decode(split < 0 ? pairs[i] : pairs[i].substring(0, split))
    if (key === "") continue
    values[key] = decode(split < 0 ? "" : pairs[i].substring(split + 1))
  }
  return values
}

function connectionParams(value) {
  var url = safeText(value)
  var result = { host: "", port: "5432", user: "", password: "", database: "", sslmode: "none", sslkey: "", sslcert: "", sslrootcert: "" }
  var match = url.match(/^postgres(?:ql)?:\/\/([^/?#]*)(?:\/([^?#]*))?(?:\?([^#]*))?$/i)
  if (!match) return result

  var authority = match[1] || ""
  var at = authority.lastIndexOf("@")
  var hostPort = authority
  if (at >= 0) {
    var auth = authority.substring(0, at)
    hostPort = authority.substring(at + 1)
    var colon = auth.indexOf(":")
    result.user = decode(colon < 0 ? auth : auth.substring(0, colon))
    result.password = decode(colon < 0 ? "" : auth.substring(colon + 1))
  }

  if (hostPort.charAt(0) === "[") {
    var end = hostPort.indexOf("]")
    result.host = end >= 0 ? hostPort.substring(1, end) : hostPort
    if (end >= 0 && hostPort.charAt(end + 1) === ":") result.port = hostPort.substring(end + 2) || "5432"
  } else {
    var portAt = hostPort.lastIndexOf(":")
    if (portAt >= 0 && /^\d+$/.test(hostPort.substring(portAt + 1))) {
      result.host = hostPort.substring(0, portAt)
      result.port = hostPort.substring(portAt + 1)
    } else {
      result.host = hostPort
    }
  }

  result.database = decode(match[2] || "")
  var query = queryValues(match[3])
  result.sslmode = SSL_MODES.indexOf(query.sslmode) >= 0 ? query.sslmode : "none"
  result.sslkey = safeText(query.sslkey)
  result.sslcert = safeText(query.sslcert)
  result.sslrootcert = safeText(query.sslrootcert)
  return result
}

function buildUrl(params) {
  var item = params || {}
  var host = safeText(item.host)
  var port = safeText(item.port || "5432")
  var user = safeText(item.user)
  var password = String(item.password === undefined || item.password === null ? "" : item.password)
  var database = safeText(item.database)
  var sslmode = SSL_MODES.indexOf(safeText(item.sslmode)) >= 0 ? safeText(item.sslmode) : "none"
  var authority = user === "" ? "" : encode(user) + (password === "" ? "" : ":" + encode(password)) + "@"
  var renderedHost = host.indexOf(":") >= 0 && host.charAt(0) !== "[" ? "[" + host + "]" : host
  authority += renderedHost + (port === "" ? "" : ":" + port)
  var query = []
  if (sslmode !== "none") query.push("sslmode=" + encode(sslmode))
  if (safeText(item.sslkey) !== "") query.push("sslkey=" + encode(item.sslkey))
  if (safeText(item.sslcert) !== "") query.push("sslcert=" + encode(item.sslcert))
  if (safeText(item.sslrootcert) !== "") query.push("sslrootcert=" + encode(item.sslrootcert))
  return "postgresql://" + authority + "/" + encode(database) + (query.length ? "?" + query.join("&") : "")
}

function normalizeConnection(raw, fallbackId) {
  var value = raw && typeof raw === "object" ? raw : {}
  return {
    id: safeText(value.id || fallbackId || ""),
    name: safeText(value.name),
    url: safeText(value.url),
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
  return /^postgres(?:ql)?:\/\/[^\s/?#]*(?:\/[^\s?#]+)(?:\?[^\s#]*)?$/i.test(safeText(value))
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
  return item.name || "PostgreSQL"
}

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
    SSL_MODES: SSL_MODES,
    connectionParams: connectionParams,
    buildUrl: buildUrl,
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
