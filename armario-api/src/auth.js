// jsonwebtoken cria e verifica os tokens de sessão
const jwt = require('jsonwebtoken');
// fail lança um erro com estado HTTP
const { fail } = require('./util');

// Segredo usado para assinar os tokens
const SECRET = process.env.JWT_SECRET || 'segredo-de-desenvolvimento-mudar-em-producao';

// Cria um token com o id do utilizador, válido 7 dias
const sign = user => jwt.sign({ id: user.id }, SECRET, { expiresIn: '7d' });

// Exige sessão iniciada e confirma na base de dados que o utilizador existe e não está bloqueado.
function authenticate(db) {
  // Devolve uma função que corre antes das rotas protegidas
  return (req, res, next) => {
    try {
      // Lê o cabeçalho Authorization
      const header = req.headers.authorization || '';
      // O token vem depois de "Bearer "
      const token = header.startsWith('Bearer ') ? header.slice(7) : null;
      // Sem token, não há sessão
      if (!token) fail(401, 'Sessão não iniciada.');
      let payload;
      // Confirma que o token é válido e não expirou
      try { payload = jwt.verify(token, SECRET); } catch { fail(401, 'Sessão inválida ou expirada.'); }
      // Procura o utilizador na base de dados
      const user = db.prepare('SELECT id, nome, email, tipo, bloqueado, motivo_bloqueio FROM utilizador WHERE id = ?').get(payload.id);
      // Utilizador apagado: sessão inválida
      if (!user) fail(401, 'Sessão inválida.');
      // Utilizador bloqueado não entra
      if (user.bloqueado) fail(403, 'Conta bloqueada: ' + (user.motivo_bloqueio || 'sem motivo indicado') + '.');
      // Guarda o utilizador no pedido para as rotas o usarem
      req.user = user;
      // Continua para a rota
      next();
    // Passa qualquer erro ao tratamento de erros
    } catch (e) { next(e); }
  };
}

// Só deixa passar se o utilizador for administrador
const onlyAdmin = (req, res, next) =>
  req.user.tipo === 'administrador' ? next() : next(Object.assign(new Error('Só para administradores.'), { status: 403 }));

// Exporta as funções para as outras partes da API
module.exports = { sign, authenticate, onlyAdmin };
