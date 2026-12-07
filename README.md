# Armário Consciente

App móvel (Flutter) para gerir o próprio armário de roupa e doar peças a outras pessoas.

**Tema:** ODS 12, Produção e Consumo Responsáveis.

**Grupo 10**
- Joana Rainha (n.º 40250469)
- Rodrigo (n.º 40250479)

Projeto Interdisciplinar 2, CTeSP em Design e Tecnologias para Aplicações Móveis, ESMAD, 2026/2027.

## O que a app faz
- Armário: lista de peças com foto, filtros por estado e categoria, e peças esquecidas.
- Nova peça: formulário que adiciona a peça à lista.
- Doar uma peça, ver doações perto de mim, pedir e acompanhar pedidos até à entrega.
- Área de administração: utilizadores, conteúdo e categorias.

## Como correr
1. Instalar o Flutter e correr `flutter pub get` na pasta da app.
2. Arrancar a API (pasta `api`): `npm install` e `npm start`. Fica em `http://localhost:3000`.
3. Correr a app no Chrome: `flutter run -d chrome`.

No emulador Android a app liga-se à API em `10.0.2.2:3000`.

## Estrutura
- `lib/screens/`: ecrãs da app (armário, doar, descobrir, pedidos, conta, administração).
- `lib/api.dart`: pedidos HTTP à API.
- `api/`: API REST em Node.js, Express e SQLite.
