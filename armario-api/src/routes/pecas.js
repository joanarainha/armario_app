// Express e router das rotas das peças
const express = require('express');
// multer recebe as fotos enviadas pela app
const multer = require('multer');
// path trata das extensões dos ficheiros
const path = require('path');
// crypto gera nomes aleatórios para as fotos
const crypto = require('crypto');
// Funções de ajuda (erros, coordenadas e distância)
const { fail, cleanCoord, validCoords, distanceKm } = require('../util');

// Tamanho máximo da foto
const MAX_FOTO = 1024 * 1024; // 1 MB (RNF05)

// Recebe a base de dados, o verificador de sessão e a pasta das fotos
module.exports = (db, authenticate, uploadsDir) => {
  const r = express.Router();
  // Configura o upload das fotos
  const upload = multer({
    storage: multer.diskStorage({
      // As fotos ficam na pasta uploads
      destination: uploadsDir,
      // Dá um nome aleatório à foto para não haver repetidos
      filename: (req, file, cb) => cb(null, crypto.randomBytes(12).toString('hex') + path.extname(file.originalname).toLowerCase()),
    }),
    // Limite de tamanho
    limits: { fileSize: MAX_FOTO },
    // Só aceita imagens JPEG, PNG ou WebP
    fileFilter: (req, file, cb) => /^image\/(jpeg|png|webp)$/.test(file.mimetype) ? cb(null, true) : cb(Object.assign(new Error('A foto tem de ser JPEG, PNG ou WebP.'), { status: 400 })),
  });
  // Cria o endereço público da foto
  const fotoUrl = f => (f ? '/uploads/' + f : null);
  // Troca o nome do ficheiro pelo endereço da foto na resposta
  const fmt = p => p && ({ ...p, foto: fotoUrl(p.foto) });

  // Procura a peça e confirma que o utilizador pode mexer nela
  function ownPeca(req) {
    // Procura a peça pelo id
    const p = db.prepare('SELECT * FROM peca WHERE id = ?').get(req.params.id);
    // Se não existir, erro 404
    if (!p) fail(404, 'Peça não encontrada.');
    // Só o dono (ou o admin) pode aceder
    if (p.dono_id !== req.user.id && req.user.tipo !== 'administrador') fail(403, 'Esta peça não é tua.');
    return p;
  }
  // Valida os campos da peça; "partial" é para alterações parciais
  function checkFields(b, partial) {
    if (!partial || b.titulo !== undefined) if (!b.titulo || !String(b.titulo).trim()) fail(422, 'O título é obrigatório.');
    if (!partial || b.tamanho !== undefined) if (!b.tamanho) fail(422, 'O tamanho é obrigatório.');
    if (!partial || b.estado_conservacao !== undefined) if (!b.estado_conservacao) fail(422, 'O estado de conservação é obrigatório.');
    // A categoria tem de existir
    if (!partial || b.categoria_id !== undefined) {
      if (!db.prepare('SELECT 1 FROM categoria WHERE id = ?').get(b.categoria_id)) fail(422, 'Categoria inexistente.');
    }
  }

  // ---------- Peças do utilizador (RF02 a RF05) ----------
  // GET /pecas: lista as peças do utilizador
  r.get('/pecas', authenticate, (req, res) => {
    // Começa só com as peças do próprio utilizador
    const where = ['dono_id = ?'], args = [req.user.id];
    // Filtro por categoria
    if (req.query.categoria_id) { where.push('categoria_id = ?'); args.push(Number(req.query.categoria_id)); }
    // Filtro por estado
    if (req.query.estado) { where.push('estado = ?'); args.push(req.query.estado); }
    // Filtro das peças esquecidas (sem uso há mais de 90 dias)
    if (req.query.esquecidas === 'true') where.push("(ultimo_uso IS NULL OR ultimo_uso < date('now','-90 days'))");
    // Corre a pesquisa na base de dados
    const rows = db.prepare(`SELECT * FROM peca WHERE ${where.join(' AND ')} ORDER BY id DESC`).all(...args);
    res.json(rows.map(fmt));
  });

  // POST /pecas: adiciona uma peça com foto
  r.post('/pecas', authenticate, upload.single('foto'), (req, res) => {
    const b = req.body || {};
    // Converte o id da categoria para número
    b.categoria_id = Number(b.categoria_id);
    // Valida os campos obrigatórios
    checkFields(b, false);
    // Guarda a peça na base de dados
    const info = db.prepare(`INSERT INTO peca (dono_id, categoria_id, titulo, tamanho, estado_conservacao, descricao, foto)
      VALUES (?, ?, ?, ?, ?, ?, ?)`).run(req.user.id, b.categoria_id, String(b.titulo).trim(), b.tamanho, b.estado_conservacao, b.descricao || null, req.file ? req.file.filename : null);
    // Devolve a peça criada
    res.status(201).json(fmt(db.prepare('SELECT * FROM peca WHERE id = ?').get(info.lastInsertRowid)));
  });

  // GET /pecas/:id: uma peça
  r.get('/pecas/:id', authenticate, (req, res) => res.json(fmt(ownPeca(req))));

  // PUT /pecas/:id: altera uma peça
  r.put('/pecas/:id', authenticate, upload.single('foto'), (req, res) => {
    const p = ownPeca(req);
    // Só o dono pode alterar
    if (p.dono_id !== req.user.id) fail(403, 'Só o dono pode alterar a peça.');
    const b = { ...req.body };
    if (b.categoria_id !== undefined) b.categoria_id = Number(b.categoria_id);
    checkFields(b, true);
    // Junta os valores novos com os que já existiam
    const n = {
      titulo: b.titulo !== undefined ? String(b.titulo).trim() : p.titulo,
      tamanho: b.tamanho ?? p.tamanho,
      estado_conservacao: b.estado_conservacao ?? p.estado_conservacao,
      descricao: b.descricao ?? p.descricao,
      categoria_id: b.categoria_id ?? p.categoria_id,
      foto: req.file ? req.file.filename : p.foto,
    };
    // Atualiza a peça na base de dados
    db.prepare('UPDATE peca SET titulo=?, tamanho=?, estado_conservacao=?, descricao=?, categoria_id=?, foto=? WHERE id=?')
      .run(n.titulo, n.tamanho, n.estado_conservacao, n.descricao, n.categoria_id, n.foto, p.id);
    res.json(fmt(db.prepare('SELECT * FROM peca WHERE id = ?').get(p.id)));
  });

  // RF02 (remover) e RF13 (moderação pelo administrador)
  // DELETE /pecas/:id: remove uma peça
  r.delete('/pecas/:id', authenticate, (req, res) => {
    const p = ownPeca(req);
    // Não deixa remover se houver pedidos em curso
    if (db.prepare("SELECT 1 FROM pedido WHERE peca_id = ? AND estado IN ('pendente','aceite')").get(p.id))
      fail(409, 'Esta peça tem pedidos em curso e não pode ser removida.');
    // Apaga os pedidos e a peça de uma só vez (transação)
    db.transaction(() => {
      db.prepare('DELETE FROM pedido WHERE peca_id = ?').run(p.id);
      db.prepare('DELETE FROM peca WHERE id = ?').run(p.id);
    })();
    res.status(204).end();
  });

  // RF03 / UC03
  // POST /pecas/:id/uso: marca a peça como usada hoje
  r.post('/pecas/:id/uso', authenticate, (req, res) => {
    const p = ownPeca(req);
    if (p.dono_id !== req.user.id) fail(403, 'Só o dono pode marcar a peça como usada.');
    // Uma peça já doada não pode ser marcada
    if (p.estado === 'doada') fail(409, 'A peça já foi doada.');
    // Atualiza a data do último uso
    db.prepare("UPDATE peca SET ultimo_uso = date('now') WHERE id = ?").run(p.id);
    res.json(fmt(db.prepare('SELECT * FROM peca WHERE id = ?').get(p.id)));
  });

  // RF05 / UC04: coloca a peça para doação com a posição do GPS (arredondada pelo servidor)
  // POST /pecas/:id/doacao: põe a peça disponível para doação
  r.post('/pecas/:id/doacao', authenticate, (req, res) => {
    const p = ownPeca(req);
    if (p.dono_id !== req.user.id) fail(403, 'Só o dono pode doar a peça.');
    // Só peças que estão no armário podem ser doadas
    if (p.estado !== 'no_armario') fail(409, 'A peça não está no armário.');
    // Lê a localização enviada pela app
    const { latitude, longitude } = req.body || {};
    // Confirma que as coordenadas são válidas
    if (!validCoords(latitude, longitude)) fail(422, 'Indica latitude e longitude válidas.');
    // Guarda a localização arredondada (privacidade)
    db.prepare("UPDATE peca SET estado='disponivel', latitude=?, longitude=? WHERE id=?").run(cleanCoord(latitude), cleanCoord(longitude), p.id);
    res.json(fmt(db.prepare('SELECT * FROM peca WHERE id = ?').get(p.id)));
  });

  // ---------- Doações (RF06 e RF07) ----------
  // Colunas públicas das doações (sem dados privados do dono)
  const publicCols = `p.id, p.titulo, p.tamanho, p.estado_conservacao, p.descricao, p.foto, p.categoria_id,
    c.nome AS categoria, u.nome AS doador, p.latitude, p.longitude`;

  // GET /doacoes: lista as doações disponíveis dos outros utilizadores
  r.get('/doacoes', authenticate, (req, res) => {
    // Só peças disponíveis e que não são do próprio utilizador
    const where = ["p.estado = 'disponivel'", 'p.dono_id != ?'], args = [req.user.id];
    // Filtro por categoria
    if (req.query.categoria_id) { where.push('p.categoria_id = ?'); args.push(Number(req.query.categoria_id)); }
    // Filtro por tamanho
    if (req.query.tamanho) { where.push('p.tamanho = ?'); args.push(req.query.tamanho); }
    // Pesquisa por texto no título ou descrição
    if (req.query.q) { where.push('(p.titulo LIKE ? OR p.descricao LIKE ?)'); args.push(`%${req.query.q}%`, `%${req.query.q}%`); }
    // Pesquisa na base de dados, juntando categoria e doador
    let rows = db.prepare(`SELECT ${publicCols} FROM peca p JOIN categoria c ON c.id = p.categoria_id
      JOIN utilizador u ON u.id = p.dono_id WHERE ${where.join(' AND ')} ORDER BY p.id DESC`).all(...args);
    // Se a app enviou a localização, filtra e ordena por distância
    if (req.query.lat !== undefined || req.query.lng !== undefined) {
      const lat = Number(req.query.lat), lng = Number(req.query.lng), raio = req.query.raio_km === undefined ? 10 : Number(req.query.raio_km);
      if (!validCoords(lat, lng) || !(raio > 0)) fail(422, 'lat, lng e raio_km têm de ser números válidos.');
      // Calcula a distância, filtra pelo raio e ordena do mais perto para o mais longe
      rows = rows
        .map(p => ({ ...p, distancia_km: Number(distanceKm(lat, lng, p.latitude, p.longitude).toFixed(1)) }))
        .filter(p => p.distancia_km <= raio)
        .sort((a, b) => a.distancia_km - b.distancia_km);
    }
    res.json(rows.map(fmt));
  });

  // GET /doacoes/:id: uma doação
  r.get('/doacoes/:id', authenticate, (req, res) => {
    const p = db.prepare(`SELECT ${publicCols} FROM peca p JOIN categoria c ON c.id = p.categoria_id
      JOIN utilizador u ON u.id = p.dono_id WHERE p.id = ? AND p.estado = 'disponivel'`).get(req.params.id);
    // Se não estiver disponível, erro 404
    if (!p) fail(404, 'Doação não encontrada.');
    res.json(fmt(p));
  });

  // Devolve as rotas para o app.js usar
  return r;
};
