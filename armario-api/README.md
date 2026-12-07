# API do Armário Consciente

API REST do projeto Armário Consciente (PI2, CTeSP DTAM). Feita em Node.js com Express, base de dados SQLite (módulo node:sqlite) e sessões com token JWT.

## Como correr

Precisas de Node.js 22.13 ou mais recente (a base de dados SQLite já vem incluída no Node, sem instalar nada extra) (https://nodejs.org).

```bash
npm install
npm start        # arranca em http://localhost:3000/api
npm test         # corre os 12 testes automáticos
```

A base de dados (`armario.db`) é criada sozinha na primeira vez, com as categorias iniciais e uma conta de administrador:

- email: `admin@armario.pt`
- palavra-passe: `Admin123!` (muda-a antes de entregar)

Variáveis opcionais: `PORT` (por omissão 3000), `JWT_SECRET` (segredo das sessões), `DB_FILE` (ficheiro da base de dados).

## Como usar

Todas as rotas começam por `/api`. Fora o registo e o login, enviam-se com o cabeçalho `Authorization: Bearer <token>`. Os erros vêm sempre em JSON: `{ "erro": "mensagem" }`.

```bash
# criar conta (devolve o token)
curl -X POST localhost:3000/api/auth/registo -H "Content-Type: application/json" \
  -d '{"nome":"Joana","email":"joana@exemplo.pt","palavra_passe":"12345678"}'

# criar uma peça com foto (multipart, foto até 1 MB)
curl -X POST localhost:3000/api/pecas -H "Authorization: Bearer $TOKEN" \
  -F titulo="Casaco de ganga" -F categoria_id=1 -F tamanho=M -F estado_conservacao="Bom estado" -F foto=@casaco.jpg

# colocar para doação (o servidor arredonda a localização a ~500 m)
curl -X POST localhost:3000/api/pecas/1/doacao -H "Authorization: Bearer $TOKEN" \
  -H "Content-Type: application/json" -d '{"latitude":41.14961,"longitude":-8.61099}'

# doações perto de mim, num raio de 5 km
curl "localhost:3000/api/doacoes?lat=41.15&lng=-8.61&raio_km=5" -H "Authorization: Bearer $TOKEN"
```

## Rotas

| Método | Rota | O que faz | Quem |
|---|---|---|---|
| POST | /auth/registo | Cria conta | Público |
| POST | /auth/login | Inicia sessão (devolve o token) | Público |
| POST | /auth/logout | Termina a sessão (a app apaga o token) | Autenticado |
| GET | /auth/eu | Dados do utilizador com sessão | Autenticado |
| GET | /pecas | Minhas peças (`categoria_id`, `estado`, `esquecidas=true`) | Utilizador |
| POST | /pecas | Cria peça (multipart, foto opcional) | Utilizador |
| GET | /pecas/:id | Detalhe | Dono ou administrador |
| PUT | /pecas/:id | Altera | Dono |
| DELETE | /pecas/:id | Remove (409 se houver pedidos em curso) | Dono ou administrador |
| POST | /pecas/:id/uso | Marca como usada | Dono |
| POST | /pecas/:id/doacao | Coloca para doação (`latitude`, `longitude`) | Dono |
| GET | /doacoes | Doações dos outros (`q`, `categoria_id`, `tamanho`, `lat`, `lng`, `raio_km`) | Utilizador |
| GET | /doacoes/:id | Detalhe de uma doação | Utilizador |
| POST | /doacoes/:id/pedidos | Pede a doação | Utilizador |
| GET | /pedidos?tipo=feitos ou recebidos | Lista de pedidos | Utilizador |
| GET | /pedidos/:id | Detalhe | Doador, recetor ou administrador |
| PATCH | /pedidos/:id | `{"estado":"aceite"}` ou `"recusado"` | Doador |
| DELETE | /pedidos/:id | Cancela (só se pendente) | Recetor |
| POST | /pedidos/:id/entrega | Doador confirma a entrega | Doador |
| POST | /pedidos/:id/rececao | Recetor confirma a receção | Recetor |
| GET | /categorias | Lista | Autenticado |
| POST, PUT, DELETE | /categorias, /categorias/:id | Gere categorias | Administrador |
| GET | /utilizadores | Lista | Administrador |
| POST | /utilizadores/:id/bloqueio | Bloqueia (`{"motivo":"..."}`) | Administrador |
| DELETE | /utilizadores/:id/bloqueio | Desbloqueia | Administrador |
| DELETE | /utilizadores/:id | Remove (com as suas peças e pedidos) | Administrador |
| GET | /estatisticas | Doações concluídas, peças reutilizadas, etc. | Administrador |

Códigos de resposta: 200, 201 (criado), 204 (sem corpo), 400 e 422 (dados inválidos), 401 (sem sessão), 403 (sem permissão ou conta bloqueada), 404, 409 (conflito), 413 (foto maior que 1 MB).

## Estrutura

```
src/schema.sql      tabelas da base de dados
src/db.js           abre a base de dados e cria os dados iniciais
src/app.js          monta o Express
src/server.js       arranca o servidor
src/auth.js         sessões (JWT) e permissões
src/routes/         auth, pecas (+ doações), pedidos, admin (categorias, utilizadores, estatísticas)
test/api.test.js    testes de ponta a ponta
uploads/            fotos das peças
```
