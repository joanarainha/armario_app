// Express e função de erros
const express = require('express');
const { fail } = require('../util');

// Recebe a base de dados e o verificador de sessão
module.exports = (db, authenticate) => {
  const r = express.Router();

  // Query base dos pedidos, com peça, recetor e doador
  const select = `SELECT pd.id, pd.estado, pd.data, pd.entrega_confirmada, pd.rececao_confirmada,
      pd.peca_id, p.titulo AS peca_titulo, p.dono_id, pd.recetor_id, ur.nome AS recetor, ud.nome AS doador
    FROM pedido pd JOIN peca p ON p.id = pd.peca_id
    JOIN utilizador ur ON ur.id = pd.recetor_id JOIN utilizador ud ON ud.id = p.dono_id`;
  // Converte 0/1 da base de dados em verdadeiro/falso
  const fmt = p => p && ({ ...p, entrega_confirmada: !!p.entrega_confirmada, rececao_confirmada: !!p.rececao_confirmada });

  // Carrega um pedido e confirma que o utilizador pode vê-lo
  function load(req, who) {
    const p = db.prepare(select + ' WHERE pd.id = ?').get(req.params.id);
    if (!p) fail(404, 'Pedido não encontrado.');
    // Verifica se é o doador ou o recetor
    const isDono = p.dono_id === req.user.id, isRecetor = p.recetor_id === req.user.id;
    if (!isDono && !isRecetor && req.user.tipo !== 'administrador') fail(403, 'Este pedido não é teu.');
    // Só o doador pode fazer esta ação
    if (who === 'doador' && !isDono) fail(403, 'Só o doador pode fazer isto.');
    // Só o recetor pode fazer esta ação
    if (who === 'recetor' && !isRecetor) fail(403, 'Só o recetor pode fazer isto.');
    return p;
  }

  // RF08 / UC06: pedir uma doação
  r.post('/doacoes/:id/pedidos', authenticate, (req, res) => {
    // A doação tem de existir
    const peca = db.prepare('SELECT * FROM peca WHERE id = ?').get(req.params.id);
    if (!peca || peca.estado === 'no_armario') fail(404, 'Doação não encontrada.');
    // Não se pode pedir uma peça própria
    if (peca.dono_id === req.user.id) fail(403, 'Não podes pedir uma peça tua.');
    // A peça tem de estar disponível
    if (peca.estado !== 'disponivel') fail(409, 'Esta peça já não está disponível.');
    // Não se pode pedir a mesma peça duas vezes
    if (db.prepare('SELECT 1 FROM pedido WHERE peca_id = ? AND recetor_id = ?').get(peca.id, req.user.id)) fail(409, 'Já pediste esta peça.');
    // Cria o pedido (fica pendente)
    const info = db.prepare('INSERT INTO pedido (peca_id, recetor_id) VALUES (?, ?)').run(peca.id, req.user.id);
    res.status(201).json(fmt(db.prepare(select + ' WHERE pd.id = ?').get(info.lastInsertRowid)));
  });

  // RF09 e RF10: feitos (como recetor) ou recebidos (como doador)
  r.get('/pedidos', authenticate, (req, res) => {
    // Por omissão mostra os pedidos feitos
    const tipo = req.query.tipo || 'feitos';
    if (!['feitos', 'recebidos'].includes(tipo)) fail(422, 'tipo deve ser "feitos" ou "recebidos".');
    // Escolhe a coluna conforme o tipo
    const col = tipo === 'feitos' ? 'pd.recetor_id' : 'p.dono_id';
    res.json(db.prepare(select + ` WHERE ${col} = ? ORDER BY pd.id DESC`).all(req.user.id).map(fmt));
  });

  // GET /pedidos/:id: um pedido
  r.get('/pedidos/:id', authenticate, (req, res) => res.json(fmt(load(req))));

  // UC07: aceitar ou recusar
  r.patch('/pedidos/:id', authenticate, (req, res) => {
    // Só o doador pode responder
    const p = load(req, 'doador');
    const estado = (req.body || {}).estado;
    if (!['aceite', 'recusado'].includes(estado)) fail(422, 'estado deve ser "aceite" ou "recusado".');
    // Só se responde a pedidos pendentes
    if (p.estado !== 'pendente') fail(409, 'Este pedido já foi respondido.');
    // Atualiza o pedido numa transação (tudo ou nada)
    db.transaction(() => {
      db.prepare('UPDATE pedido SET estado = ? WHERE id = ?').run(estado, p.id);
      // Se aceitar, a peça fica reservada
      if (estado === 'aceite') {
        db.prepare("UPDATE peca SET estado = 'reservada' WHERE id = ?").run(p.peca_id);
        // e os outros pedidos pendentes dessa peça são recusados
        db.prepare("UPDATE pedido SET estado = 'recusado' WHERE peca_id = ? AND id != ? AND estado = 'pendente'").run(p.peca_id, p.id);
      }
    })();
    res.json(fmt(db.prepare(select + ' WHERE pd.id = ?').get(p.id)));
  });

  // RF09: cancelar (só enquanto pendente)
  r.delete('/pedidos/:id', authenticate, (req, res) => {
    const p = load(req, 'recetor');
    // Só se cancelam pedidos pendentes
    if (p.estado !== 'pendente') fail(409, 'Só se podem cancelar pedidos pendentes.');
    db.prepare('DELETE FROM pedido WHERE id = ?').run(p.id);
    res.status(204).end();
  });

  // RF11 / UC08: cada parte confirma; com as duas confirmações o pedido fica concluído
  // Cria a rota de confirmação (entrega ou receção)
  function confirm(col, who) {
    return (req, res) => {
      const p = load(req, who);
      // O pedido tem de estar aceite
      if (p.estado !== 'aceite') fail(409, 'O pedido tem de estar aceite.');
      db.transaction(() => {
        // Marca a confirmação desta parte
        db.prepare(`UPDATE pedido SET ${col} = 1 WHERE id = ?`).run(p.id);
        const q = db.prepare('SELECT entrega_confirmada AS e, rececao_confirmada AS r FROM pedido WHERE id = ?').get(p.id);
        // Se as duas partes confirmaram, o pedido fica concluído e a peça doada
        if (q.e && q.r) {
          db.prepare("UPDATE pedido SET estado = 'concluido' WHERE id = ?").run(p.id);
          db.prepare("UPDATE peca SET estado = 'doada' WHERE id = ?").run(p.peca_id);
        }
      })();
      res.json(fmt(db.prepare(select + ' WHERE pd.id = ?').get(p.id)));
    };
  }
  // Confirmação do doador (entrega)
  r.post('/pedidos/:id/entrega', authenticate, confirm('entrega_confirmada', 'doador'));
  // Confirmação do recetor (receção)
  r.post('/pedidos/:id/rececao', authenticate, confirm('rececao_confirmada', 'recetor'));

  // Devolve as rotas para o app.js usar
  return r;
};
