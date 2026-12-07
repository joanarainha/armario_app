// Módulo SQLite que já vem com o Node
const { DatabaseSync } = require('node:sqlite');
const fs = require('fs');
const path = require('path');
// bcryptjs serve para guardar palavras-passe com hash
const bcrypt = require('bcryptjs');

// Abre (ou cria) o ficheiro armario.db
function openDb(file = process.env.DB_FILE || path.join(__dirname, '..', 'armario.db')) {
  const db = new DatabaseSync(file);
  // Ativa as chaves estrangeiras (ligações entre tabelas)
  db.exec('PRAGMA foreign_keys = ON');
  // O módulo sqlite do Node não traz transaction(); esta função faz o mesmo (tudo ou nada).
  db.transaction = fn => (...args) => {
    // Começa a transação
    db.exec('BEGIN');
    // Se correr tudo bem guarda; se der erro desfaz
    try { const r = fn(...args); db.exec('COMMIT'); return r; }
    catch (e) { db.exec('ROLLBACK'); throw e; }
  };
  // Cria as tabelas a partir do schema.sql, se ainda não existirem
  db.exec(fs.readFileSync(path.join(__dirname, 'schema.sql'), 'utf8'));
  // Insere os dados iniciais
  seed(db);
  return db;
}

// Dados iniciais: categorias e uma conta de administrador (só se ainda não existirem).
function seed(db) {
  // Se não há categorias, cria as iniciais
  if (db.prepare('SELECT COUNT(*) AS n FROM categoria').get().n === 0) {
    const ins = db.prepare('INSERT INTO categoria (nome) VALUES (?)');
    ['Casacos', 'Vestidos', 'Calças', 'Camisolas', 'Camisas', 'Sapatos', 'Acessórios'].forEach(n => ins.run(n));
  }
  // Se não há administrador, cria o admin com a palavra-passe em hash
  if (db.prepare("SELECT COUNT(*) AS n FROM utilizador WHERE tipo = 'administrador'").get().n === 0) {
    db.prepare("INSERT INTO utilizador (nome, email, palavra_passe, tipo) VALUES (?, ?, ?, 'administrador')")
      .run('Administrador', 'admin@armario.pt', bcrypt.hashSync('Admin123!', 10));
  }
}

module.exports = { openDb };
