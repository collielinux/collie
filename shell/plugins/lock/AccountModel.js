// The full name an account was given, from the text of /etc/passwd: the first
// comma-separated part of its GECOS field, where "&" stands for the login name.
// An account without one goes by its login name.
function displayName(passwd, userName) {
  var lines = String(passwd || "").split("\n")
  for (var i = 0; i < lines.length; i++) {
    var fields = lines[i].split(":")
    if (fields[0] !== userName || fields.length < 7) continue
    var login = userName.charAt(0).toUpperCase() + userName.slice(1)
    return fields[4].split(",")[0].split("&").join(login).trim() || userName
  }
  return userName
}

if (typeof module !== "undefined") {
  module.exports = {
    displayName: displayName
  }
}
