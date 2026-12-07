const { DatabaseSync } = require("node:sqlite");
const d = new DatabaseSync("armario.db");
d.exec("UPDATE sqlite_sequence SET seq = (SELECT COALESCE(MAX(id),0) FROM utilizador) WHERE name = 'utilizador'");
console.log("feito");
