const test = require('node:test');
const assert = require('node:assert/strict');
const os = require('node:os');
const fs = require('node:fs');
const path = require('node:path');
const { createApp } = require('../src/app');
const { openDb } = require('../src/db');

let server, base;
test.before(async () => {
  const uploadsDir = fs.mkdtempSync(path.join(os.tmpdir(), 'armario-'));
  const app = createApp({ db: openDb(':memory:'), uploadsDir });
  await new Promise(r => { server = app.listen(0, r); });
  base = `http://localhost:${server.address().port}/api`;
});
test.after(() => server.close());

async function call(method, url, { token, body, form } = {}) {
  const headers = {};
  if (token) headers.Authorization = 'Bearer ' + token;
  let payload;
  if (form) payload = form;
  else if (body !== undefined) { headers['Content-Type'] = 'application/json'; payload = JSON.stringify(body); }
  const res = await fetch(base + url, { method, headers, body: payload });
  const text = await res.text();
  return { status: res.status, body: text ? JSON.parse(text) : null };
}
const register = async (n, email) => (await call('POST', '/auth/registo', { body: { nome: n, email, palavra_passe: 'segredo123' } })).body.token;
const login = async (email, pw) => call('POST', '/auth/login', { body: { email, palavra_passe: pw } });
const peca = (token, extra = {}) => {
  const f = new FormData();
  Object.entries({ titulo: 'Casaco de ganga', categoria_id: 1, tamanho: 'M', estado_conservacao: 'Bom estado', ...extra }).forEach(([k, v]) => f.append(k, v));
  return call('POST', '/pecas', { token, form: f });
};

let ana, rui, admin, pecaId, pedidoId;

test('conta: registo, duplicado, validações e login', async () => {
  ana = await register('Ana', 'ana@exemplo.pt');
  rui = await register('Rui', 'rui@exemplo.pt');
  assert.ok(ana && rui);
  assert.equal((await call('POST', '/auth/registo', { body: { nome: 'X', email: 'ana@exemplo.pt', palavra_passe: 'segredo123' } })).status, 409);
  assert.equal((await call('POST', '/auth/registo', { body: { nome: 'X', email: 'x@y.pt', palavra_passe: 'curta' } })).status, 422);
  assert.equal((await call('POST', '/auth/registo', { body: { nome: '', email: 'x@y.pt', palavra_passe: 'segredo123' } })).status, 422);
  assert.equal((await login('ana@exemplo.pt', 'errada')).status, 401);
  const ad = await login('admin@armario.pt', 'Admin123!');
  assert.equal(ad.status, 200);
  admin = ad.body.token;
  assert.equal((await call('GET', '/auth/eu', { token: ana })).body.tipo, 'regular');
});

test('perfil: editar nome/email e alterar palavra-passe', async () => {
  const novo = await register('Eva', 'eva@exemplo.pt');
  const ed = await call('PUT', '/auth/eu', { token: novo, body: { nome: 'Eva Silva', email: 'eva.silva@exemplo.pt' } });
  assert.equal(ed.status, 200);
  assert.equal(ed.body.utilizador.nome, 'Eva Silva');
  assert.equal((await call('PUT', '/auth/eu', { token: ed.body.token, body: { nome: 'Eva', email: 'ana@exemplo.pt' } })).status, 409);
  assert.equal((await call('PUT', '/auth/eu', { token: ed.body.token, body: { nome: '', email: 'eva@exemplo.pt' } })).status, 422);
  assert.equal((await call('PUT', '/auth/palavra-passe', { token: ed.body.token, body: { atual: 'errada', nova: 'novasenha123' } })).status, 401);
  assert.equal((await call('PUT', '/auth/palavra-passe', { token: ed.body.token, body: { atual: 'segredo123', nova: 'curta' } })).status, 422);
  assert.equal((await call('PUT', '/auth/palavra-passe', { token: ed.body.token, body: { atual: 'segredo123', nova: 'novasenha123' } })).status, 204);
  assert.equal((await login('eva.silva@exemplo.pt', 'novasenha123')).status, 200);
  assert.equal((await login('eva.silva@exemplo.pt', 'segredo123')).status, 401);
});

test('segurança: rotas exigem sessão e tipo de utilizador', async () => {
  assert.equal((await call('GET', '/pecas')).status, 401);
  assert.equal((await call('GET', '/pecas', { token: 'lixo' })).status, 401);
  assert.equal((await call('GET', '/utilizadores', { token: ana })).status, 403);
  assert.equal((await call('POST', '/categorias', { token: ana, body: { nome: 'Novo' } })).status, 403);
});

test('peças: criar com foto, validar, listar, alterar', async () => {
  const bad = await peca(ana, { titulo: '' });
  assert.equal(bad.status, 422);
  assert.equal((await peca(ana, { categoria_id: 999 })).status, 422);

  const f = new FormData();
  [['titulo', 'Casaco de ganga'], ['categoria_id', 1], ['tamanho', 'M'], ['estado_conservacao', 'Bom estado']].forEach(([k, v]) => f.append(k, v));
  f.append('foto', new Blob([Buffer.alloc(1000, 1)], { type: 'image/png' }), 'foto.png');
  const ok = await call('POST', '/pecas', { token: ana, form: f });
  assert.equal(ok.status, 201);
  assert.equal(ok.body.estado, 'no_armario');
  assert.match(ok.body.foto, /^\/uploads\//);
  pecaId = ok.body.id;

  const big = new FormData();
  [['titulo', 'Grande'], ['categoria_id', 1], ['tamanho', 'M'], ['estado_conservacao', 'Bom']].forEach(([k, v]) => big.append(k, v));
  big.append('foto', new Blob([Buffer.alloc(1024 * 1024 + 10, 1)], { type: 'image/png' }), 'grande.png');
  assert.equal((await call('POST', '/pecas', { token: ana, form: big })).status, 413);

  const txt = new FormData();
  [['titulo', 'Txt'], ['categoria_id', 1], ['tamanho', 'M'], ['estado_conservacao', 'Bom']].forEach(([k, v]) => txt.append(k, v));
  txt.append('foto', new Blob(['abc'], { type: 'text/plain' }), 'a.txt');
  assert.equal((await call('POST', '/pecas', { token: ana, form: txt })).status, 400);

  const list = await call('GET', '/pecas', { token: ana });
  assert.equal(list.body.length, 1);
  assert.equal((await call('GET', '/pecas', { token: rui })).body.length, 0);
  assert.equal((await call('GET', '/pecas?esquecidas=true', { token: ana })).body.length, 1);
  assert.equal((await call('GET', `/pecas/${pecaId}`, { token: rui })).status, 403);
  assert.equal((await call('PUT', `/pecas/${pecaId}`, { token: rui, body: { titulo: 'x' } })).status, 403);
  const put = await call('PUT', `/pecas/${pecaId}`, { token: ana, body: { titulo: 'Casaco azul' } });
  assert.equal(put.body.titulo, 'Casaco azul');
});

test('uso: marcar como usada tira a peça das esquecidas', async () => {
  const r = await call('POST', `/pecas/${pecaId}/uso`, { token: ana });
  assert.equal(r.status, 200);
  assert.ok(r.body.ultimo_uso);
  assert.equal((await call('GET', '/pecas?esquecidas=true', { token: ana })).body.length, 0);
});

test('doação: GPS validado e coordenadas arredondadas', async () => {
  assert.equal((await call('POST', `/pecas/${pecaId}/doacao`, { token: ana, body: {} })).status, 422);
  assert.equal((await call('POST', `/pecas/${pecaId}/doacao`, { token: ana, body: { latitude: 200, longitude: 0 } })).status, 422);
  assert.equal((await call('POST', `/pecas/${pecaId}/doacao`, { token: rui, body: { latitude: 41, longitude: -8 } })).status, 403);
  const r = await call('POST', `/pecas/${pecaId}/doacao`, { token: ana, body: { latitude: 41.14961, longitude: -8.61099 } });
  assert.equal(r.status, 200);
  assert.equal(r.body.estado, 'disponivel');
  assert.equal(r.body.latitude, 41.15);
  assert.equal(r.body.longitude, -8.61);
  assert.equal((await call('POST', `/pecas/${pecaId}/doacao`, { token: ana, body: { latitude: 41, longitude: -8 } })).status, 409);
});

test('doações: lista, filtros e perto de mim', async () => {
  assert.equal((await call('GET', '/doacoes', { token: ana })).body.length, 0); // não vê as próprias
  const all = await call('GET', '/doacoes', { token: rui });
  assert.equal(all.body.length, 1);
  assert.equal(all.body[0].doador, 'Ana');
  assert.equal((await call('GET', '/doacoes?q=azul', { token: rui })).body.length, 1);
  assert.equal((await call('GET', '/doacoes?q=vestido', { token: rui })).body.length, 0);
  assert.equal((await call('GET', '/doacoes?tamanho=S', { token: rui })).body.length, 0);
  const near = await call('GET', '/doacoes?lat=41.15&lng=-8.61&raio_km=5', { token: rui });
  assert.equal(near.body.length, 1);
  assert.equal(near.body[0].distancia_km, 0);
  assert.equal((await call('GET', '/doacoes?lat=38.72&lng=-9.14&raio_km=5', { token: rui })).body.length, 0); // Lisboa
  assert.equal((await call('GET', '/doacoes?lat=abc&lng=1', { token: rui })).status, 422);
  assert.equal((await call('GET', `/doacoes/${pecaId}`, { token: rui })).status, 200);
});

test('pedidos: pedir, regras e responder', async () => {
  assert.equal((await call('POST', `/doacoes/${pecaId}/pedidos`, { token: ana })).status, 403); // peça própria
  const p = await call('POST', `/doacoes/${pecaId}/pedidos`, { token: rui });
  assert.equal(p.status, 201);
  assert.equal(p.body.estado, 'pendente');
  pedidoId = p.body.id;
  assert.equal((await call('POST', `/doacoes/${pecaId}/pedidos`, { token: rui })).status, 409); // repetido

  assert.equal((await call('GET', '/pedidos?tipo=feitos', { token: rui })).body.length, 1);
  assert.equal((await call('GET', '/pedidos?tipo=recebidos', { token: ana })).body.length, 1);
  assert.equal((await call('GET', '/pedidos?tipo=recebidos', { token: rui })).body.length, 0);
  assert.equal((await call('GET', '/pedidos?tipo=x', { token: rui })).status, 422);

  // a peça com pedidos pendentes não pode ser removida
  assert.equal((await call('DELETE', `/pecas/${pecaId}`, { token: ana })).status, 409);
  // só o doador responde
  assert.equal((await call('PATCH', `/pedidos/${pedidoId}`, { token: rui, body: { estado: 'aceite' } })).status, 403);
  assert.equal((await call('PATCH', `/pedidos/${pedidoId}`, { token: ana, body: { estado: 'talvez' } })).status, 422);
});

test('pedidos: aceitar reserva a peça e recusa os outros pedidos', async () => {
  const sofia = await register('Sofia', 'sofia@exemplo.pt');
  const p2 = await call('POST', `/doacoes/${pecaId}/pedidos`, { token: sofia });
  assert.equal(p2.status, 201);

  const ac = await call('PATCH', `/pedidos/${pedidoId}`, { token: ana, body: { estado: 'aceite' } });
  assert.equal(ac.body.estado, 'aceite');
  assert.equal((await call('GET', `/pedidos/${p2.body.id}`, { token: sofia })).body.estado, 'recusado');
  assert.equal((await call('GET', `/pecas/${pecaId}`, { token: ana })).body.estado, 'reservada');
  assert.equal((await call('PATCH', `/pedidos/${pedidoId}`, { token: ana, body: { estado: 'recusado' } })).status, 409);
  assert.equal((await call('DELETE', `/pedidos/${pedidoId}`, { token: rui })).status, 409); // já não está pendente
  assert.equal((await call('POST', `/doacoes/${pecaId}/pedidos`, { token: await register('Eva', 'eva@exemplo.pt') })).status, 409); // reservada
});

test('entrega e receção: só conclui com as duas confirmações', async () => {
  assert.equal((await call('POST', `/pedidos/${pedidoId}/entrega`, { token: rui })).status, 403);
  const e = await call('POST', `/pedidos/${pedidoId}/entrega`, { token: ana });
  assert.equal(e.body.entrega_confirmada, true);
  assert.equal(e.body.estado, 'aceite'); // falta a receção
  const r = await call('POST', `/pedidos/${pedidoId}/rececao`, { token: rui });
  assert.equal(r.body.estado, 'concluido');
  assert.equal((await call('GET', `/pecas/${pecaId}`, { token: ana })).body.estado, 'doada');
  assert.equal((await call('POST', `/pecas/${pecaId}/uso`, { token: ana })).status, 409); // doada
});

test('cancelar pedido pendente', async () => {
  const novo = (await peca(ana, { titulo: 'Vestido' })).body;
  await call('POST', `/pecas/${novo.id}/doacao`, { token: ana, body: { latitude: 41.1, longitude: -8.6 } });
  const p = await call('POST', `/doacoes/${novo.id}/pedidos`, { token: rui });
  assert.equal((await call('DELETE', `/pedidos/${p.body.id}`, { token: ana })).status, 403);
  assert.equal((await call('DELETE', `/pedidos/${p.body.id}`, { token: rui })).status, 204);
  assert.equal((await call('GET', `/pedidos/${p.body.id}`, { token: rui })).status, 404);
});

test('administração: categorias, bloqueio, moderação, estatísticas, remoção', async () => {
  const c = await call('POST', '/categorias', { token: admin, body: { nome: 'Chapéus' } });
  assert.equal(c.status, 201);
  assert.equal((await call('POST', '/categorias', { token: admin, body: { nome: 'Chapéus' } })).status, 409);
  assert.equal((await call('PUT', `/categorias/${c.body.id}`, { token: admin, body: { nome: 'Gorros' } })).body.nome, 'Gorros');
  assert.equal((await call('DELETE', '/categorias/1', { token: admin })).status, 409); // tem peças
  assert.equal((await call('DELETE', `/categorias/${c.body.id}`, { token: admin })).status, 204);

  const users = (await call('GET', '/utilizadores', { token: admin })).body;
  assert.equal(users.length >= 4, true);
  const rui_ = users.find(u => u.email === 'rui@exemplo.pt');
  assert.equal((await call('POST', `/utilizadores/${rui_.id}/bloqueio`, { token: admin, body: {} })).status, 422);
  assert.equal((await call('POST', `/utilizadores/${rui_.id}/bloqueio`, { token: admin, body: { motivo: 'Spam' } })).status, 200);
  assert.equal((await call('GET', '/pecas', { token: rui })).status, 403);
  const l = await login('rui@exemplo.pt', 'segredo123');
  assert.equal(l.status, 403);
  assert.match(l.body.erro, /Spam/);
  assert.equal((await call('DELETE', `/utilizadores/${rui_.id}/bloqueio`, { token: admin })).status, 200);
  assert.equal((await call('GET', '/pecas', { token: rui })).status, 200);

  // moderar: o administrador remove uma peça de outro utilizador
  const m = (await peca(ana, { titulo: 'Inadequada' })).body;
  assert.equal((await call('DELETE', `/pecas/${m.id}`, { token: admin })).status, 204);
  assert.equal((await call('GET', `/pecas/${m.id}`, { token: ana })).status, 404);

  const st = (await call('GET', '/estatisticas', { token: admin })).body;
  assert.equal(st.doacoes_concluidas, 1);
  assert.equal(st.pecas_reutilizadas, 1);

  const adminId = users.find(u => u.tipo === 'administrador').id;
  assert.equal((await call('DELETE', `/utilizadores/${adminId}`, { token: admin })).status, 409);
  assert.equal((await call('DELETE', `/utilizadores/${rui_.id}`, { token: admin })).status, 204);
  assert.equal((await call('GET', '/auth/eu', { token: rui })).status, 401);
});

test('rotas desconhecidas e JSON inválido dão erro em JSON', async () => {
  const r = await call('GET', '/nao-existe', { token: ana });
  assert.equal(r.status, 404);
  assert.ok(r.body.erro);
  const res = await fetch(base + '/auth/login', { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: '{mau' });
  assert.equal(res.status, 400);
});
