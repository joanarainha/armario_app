// Express é a biblioteca que cria a API
const express = require('express');
// cors deixa a app Flutter (outro endereço) falar com a API
const cors = require('cors');
// fs e path servem para mexer em pastas e ficheiros
const fs = require('fs');
const path = require('path');
// openDb abre a base de dados SQLite
const { openDb } = require('./db');
// authenticate verifica a sessão; onlyAdmin só deixa passar administradores
const { authenticate, onlyAdmin } = require('./auth');

// Cria a aplicação Express. Recebe a base de dados e a pasta das fotos para os testes poderem usar as suas.
function createApp({ db = openDb(), uploadsDir = path.join(__dirname, '..', 'uploads') } = {}) {
  // Cria a pasta das fotos se ainda não existir
  fs.mkdirSync(uploadsDir, { recursive: true });
  // Prepara o verificador de sessão com a base de dados
  const auth = authenticate(db);
  // Cria a aplicação
  const app = express();
  // Permite pedidos vindos de outras origens (a app)
  app.use(cors());
  // Faz o Express entender o corpo dos pedidos em JSON
  app.use(express.json());
  // Serve as fotos guardadas como ficheiros públicos em /uploads
  app.use('/uploads', express.static(uploadsDir));

  // Rotas de registo e login
  app.use('/api/auth', require('./routes/auth')(db, auth));
  // Rotas das peças e das doações
  app.use('/api', require('./routes/pecas')(db, auth, uploadsDir));
  // Rotas dos pedidos
  app.use('/api', require('./routes/pedidos')(db, auth));
  // Rotas do administrador (só para admins)
  app.use('/api', require('./routes/admin')(db, auth, onlyAdmin));

  // Qualquer outro endereço da API devolve erro 404
  app.use('/api', (req, res) => res.status(404).json({ erro: 'Rota não encontrada.' }));

  // Erros: sempre em JSON { erro: "mensagem" }
  // Esta função apanha todos os erros e responde sempre em JSON
  app.use((err, req, res, next) => {
    // Estado HTTP e mensagem do erro (500 se não houver outro)
    let status = err.status || 500, msg = err.message;
    // Foto demasiado grande
    if (err.code === 'LIMIT_FILE_SIZE') { status = 413; msg = 'A foto não pode ter mais de 1 MB.'; }
    // JSON mal escrito
    else if (err.type === 'entity.parse.failed') { status = 400; msg = 'JSON inválido.'; }
    // Erro inesperado: mostra na consola e envia mensagem genérica
    else if (!err.status && !err.code) { console.error(err); msg = 'Erro interno do servidor.'; }
    // Envia a resposta de erro à app
    res.status(status).json({ erro: msg });
  });

  // Guarda a base de dados na app para os testes poderem usá-la
  app.db = db;
  return app;
}

// Exporta a função para o server.js e os testes
module.exports = { createApp };
