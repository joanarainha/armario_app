// Express e função de erros
const express = require('express');
const { fail } = require('../util');

// Recebe também onlyAdmin, que limita as rotas ao administrador
module.exports = (db, authenticate, onlyAdmin) => {
  const r = express.Router();

  // ---------- Categorias (RF14): qualquer utilizador lê, só o administrador altera ----------
  // GET /categorias: lista as categorias (qualquer utilizador)
  r.get('/categorias', authenticate, (req, res) => res.json(db.prepare('SELECT id, nome FROM categoria ORDER BY nome').all()));

  // Lê e valida o nome da categoria enviado
  const nome = req => {
    const n = String((req.body || {}).nome || '').trim();
    if (!n) fail(422, 'O nome é obrigatório.');
    return n;
  };
  // POST /categorias: cria uma categoria (só admin)
  r.post('/categorias', authenticate, onlyAdmin, (req, res) => {
    const n = nome(req);
    // Não deixa criar uma categoria repetida
    if (db.prepare('SELECT 1 FROM categoria WHERE nome = ?').get(n)) fail(409, 'Essa categoria já existe.');
    const info = db.prepare('INSERT INTO categoria (nome) VALUES (?)').run(n);
    res.status(201).json({ id: info.lastInsertRowid, nome: n });
  });
  // PUT /categorias/:id: muda o nome
  r.put('/categorias/:id', authenticate, onlyAdmin, (req, res) => {
    if (!db.prepare('SELECT 1 FROM categoria WHERE id = ?').get(req.params.id)) fail(404, 'Categoria não encontrada.');
    const n = nome(req);
    if (db.prepare('SELECT 1 FROM categoria WHERE nome = ? AND id != ?').get(n, req.params.id)) fail(409, 'Essa categoria já existe.');
    db.prepare('UPDATE categoria SET nome = ? WHERE id = ?').run(n, req.params.id);
    res.json({ id: Number(req.params.id), nome: n });
  });
  // DELETE /categorias/:id: apaga uma categoria
  r.delete('/categorias/:id', authenticate, onlyAdmin, (req, res) => {
    if (!db.prepare('SELECT 1 FROM categoria WHERE id = ?').get(req.params.id)) fail(404, 'Categoria não encontrada.');
    // Não deixa apagar se houver peças nessa categoria
    if (db.prepare('SELECT 1 FROM peca WHERE categoria_id = ?').get(req.params.id)) fail(409, 'Há peças nesta categoria.');
    db.prepare('DELETE FROM categoria WHERE id = ?').run(req.params.id);
    res.status(204).end();
  });

  // ---------- Utilizadores (RF12) ----------
  // GET /utilizadores: lista todos os utilizadores (só admin)
  r.get('/utilizadores', authenticate, onlyAdmin, (req, res) => {
    const rows = db.prepare('SELECT id, nome, email, tipo, bloqueado, motivo_bloqueio FROM utilizador ORDER BY id').all();
    res.json(rows.map(u => ({ ...u, bloqueado: !!u.bloqueado })));
  });

  // Procura o utilizador e impede o admin de mexer na própria conta
  function target(req) {
    const u = db.prepare('SELECT * FROM utilizador WHERE id = ?').get(req.params.id);
    if (!u) fail(404, 'Utilizador não encontrado.');
    if (u.id === req.user.id) fail(409, 'Não podes fazer isto à tua própria conta.');
    return u;
  }
  // POST /utilizadores/:id/bloqueio: bloqueia com um motivo
  r.post('/utilizadores/:id/bloqueio', authenticate, onlyAdmin, (req, res) => {
    const u = target(req);
    const motivo = String((req.body || {}).motivo || '').trim();
    if (!motivo) fail(422, 'O motivo do bloqueio é obrigatório.');
    db.prepare('UPDATE utilizador SET bloqueado = 1, motivo_bloqueio = ? WHERE id = ?').run(motivo, u.id);
    res.json({ id: u.id, bloqueado: true, motivo_bloqueio: motivo });
  });
  // DELETE /utilizadores/:id/bloqueio: desbloqueia
  r.delete('/utilizadores/:id/bloqueio', authenticate, onlyAdmin, (req, res) => {
    const u = target(req);
    db.prepare('UPDATE utilizador SET bloqueado = 0, motivo_bloqueio = NULL WHERE id = ?').run(u.id);
    res.json({ id: u.id, bloqueado: false });
  });
  // DELETE /utilizadores/:id: remove o utilizador e os seus dados
  r.delete('/utilizadores/:id', authenticate, onlyAdmin, (req, res) => {
    const u = target(req);
    // Apaga pedidos, peças e utilizador numa transação
    db.transaction(() => {
      db.prepare('DELETE FROM pedido WHERE recetor_id = ? OR peca_id IN (SELECT id FROM peca WHERE dono_id = ?)').run(u.id, u.id);
      db.prepare('DELETE FROM peca WHERE dono_id = ?').run(u.id);
      db.prepare('DELETE FROM utilizador WHERE id = ?').run(u.id);
    })();
    res.status(204).end();
  });

  // ---------- Estatísticas (RF15) ----------
  // GET /estatisticas: números para o painel do admin
  r.get('/estatisticas', authenticate, onlyAdmin, (req, res) => {
    // Função que conta linhas com uma query SQL
    const n = sql => db.prepare(sql).get().n;
    res.json({
      doacoes_concluidas: n("SELECT COUNT(*) AS n FROM pedido WHERE estado = 'concluido'"),
      pecas_reutilizadas: n("SELECT COUNT(*) AS n FROM peca WHERE estado = 'doada'"),
      pecas_disponiveis: n("SELECT COUNT(*) AS n FROM peca WHERE estado = 'disponivel'"),
      utilizadores: n("SELECT COUNT(*) AS n FROM utilizador WHERE tipo = 'regular'"),
    });
  });

  // Devolve as rotas para o app.js usar
  return r;
};
