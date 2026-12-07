// Router do Express para agrupar as rotas de autenticação
const express = require('express');
// bcrypt compara e cria hashes de palavras-passe
const bcrypt = require('bcryptjs');
// sign cria o token de sessão
const { sign } = require('../auth');
const { fail } = require('../util');

// Esta função recebe a base de dados e devolve as rotas
module.exports = (db, authenticate) => {
  // Cria o conjunto de rotas
  const r = express.Router();
  // Verifica se o email tem um formato válido
  const emailOk = e => typeof e === 'string' && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e);

  // RF01 / UC10: registar conta (tipo "regular")
  // POST /auth/registo
  r.post('/registo', (req, res) => {
    // Lê os dados enviados pela app
    const { nome, email, palavra_passe } = req.body || {};
    // O nome não pode estar vazio
    if (!nome || !String(nome).trim()) fail(422, 'O nome é obrigatório.');
    // O email tem de ser válido
    if (!emailOk(email)) fail(422, 'Email inválido.');
    // A palavra-passe precisa de pelo menos 8 caracteres
    if (typeof palavra_passe !== 'string' || palavra_passe.length < 8) fail(422, 'A palavra-passe deve ter pelo menos 8 caracteres.');
    // Não deixa registar um email que já existe
    if (db.prepare('SELECT 1 FROM utilizador WHERE email = ?').get(email.toLowerCase())) fail(409, 'Este email já está registado.');
    // Guarda o utilizador com a palavra-passe em hash
    const info = db.prepare("INSERT INTO utilizador (nome, email, palavra_passe, tipo) VALUES (?, ?, ?, 'regular')")
      .run(String(nome).trim(), email.toLowerCase(), bcrypt.hashSync(palavra_passe, 10));
    // Dados do utilizador que voltam para a app
    const user = { id: info.lastInsertRowid, nome: String(nome).trim(), email: email.toLowerCase(), tipo: 'regular' };
    // Responde 201 (criado) com o token e o utilizador
    res.status(201).json({ token: sign(user), utilizador: user });
  });

  // RF01 / UC01: iniciar sessão
  // POST /auth/login
  r.post('/login', (req, res) => {
    const { email, palavra_passe } = req.body || {};
    // Procura o utilizador pelo email
    const u = typeof email === 'string' ? db.prepare('SELECT * FROM utilizador WHERE email = ?').get(email.toLowerCase()) : null;
    // Se não existir ou a palavra-passe não bater, dá erro 401
    if (!u || typeof palavra_passe !== 'string' || !bcrypt.compareSync(palavra_passe, u.palavra_passe)) fail(401, 'Email ou palavra-passe incorretos.');
    // Conta bloqueada não pode entrar
    if (u.bloqueado) fail(403, 'Conta bloqueada: ' + (u.motivo_bloqueio || 'sem motivo indicado') + '.');
    // Devolve o token e os dados do utilizador
    res.json({ token: sign(u), utilizador: { id: u.id, nome: u.nome, email: u.email, tipo: u.tipo } });
  });

  // O token é guardado pela app; terminar sessão = a app apaga-o. A rota existe para a app a poder chamar.
  // POST /auth/logout (a app é que apaga o token)
  r.post('/logout', authenticate, (req, res) => res.status(204).end());

  // GET /auth/eu: devolve quem tem sessão iniciada
  r.get('/eu', authenticate, (req, res) => {
    const { id, nome, email, tipo } = req.user;
    res.json({ id, nome, email, tipo });
  });

  // PUT /auth/eu: editar o nome e o email do próprio utilizador (ecrã "Editar perfil")
  r.put('/eu', authenticate, (req, res) => {
    const { nome, email } = req.body || {};
    // Mesmas regras do registo
    if (!nome || !String(nome).trim()) fail(422, 'O nome é obrigatório.');
    if (!emailOk(email)) fail(422, 'Email inválido.');
    // O email não pode ser de outra pessoa
    const outro = db.prepare('SELECT id FROM utilizador WHERE email = ? AND id <> ?').get(email.toLowerCase(), req.user.id);
    if (outro) fail(409, 'Este email já está registado.');
    db.prepare('UPDATE utilizador SET nome = ?, email = ? WHERE id = ?').run(String(nome).trim(), email.toLowerCase(), req.user.id);
    const user = { id: req.user.id, nome: String(nome).trim(), email: email.toLowerCase(), tipo: req.user.tipo };
    // Devolve um token novo, porque o email mudou
    res.json({ token: sign(user), utilizador: user });
  });

  // PUT /auth/palavra-passe: alterar a palavra-passe (ecrã "Alterar palavra-passe")
  r.put('/palavra-passe', authenticate, (req, res) => {
    const { atual, nova } = req.body || {};
    const u = db.prepare('SELECT palavra_passe FROM utilizador WHERE id = ?').get(req.user.id);
    // A palavra-passe atual tem de estar certa
    if (typeof atual !== 'string' || !bcrypt.compareSync(atual, u.palavra_passe)) fail(401, 'A palavra-passe atual está incorreta.');
    // A nova precisa de pelo menos 8 caracteres
    if (typeof nova !== 'string' || nova.length < 8) fail(422, 'A nova palavra-passe deve ter pelo menos 8 caracteres.');
    db.prepare('UPDATE utilizador SET palavra_passe = ? WHERE id = ?').run(bcrypt.hashSync(nova, 10), req.user.id);
    res.status(204).end();
  });

  // Devolve as rotas para o app.js usar
  return r;
};
