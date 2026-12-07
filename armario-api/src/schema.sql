PRAGMA foreign_keys = ON;

-- Tabela das categorias de peças
CREATE TABLE IF NOT EXISTS categoria (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  nome TEXT NOT NULL UNIQUE
);

-- Tabela dos utilizadores (a palavra-passe fica em hash)
CREATE TABLE IF NOT EXISTS utilizador (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  nome TEXT NOT NULL,
  email TEXT NOT NULL UNIQUE,
  palavra_passe TEXT NOT NULL,
  tipo TEXT NOT NULL DEFAULT 'regular' CHECK (tipo IN ('regular','administrador')),
  bloqueado INTEGER NOT NULL DEFAULT 0,
  motivo_bloqueio TEXT
);

-- Tabela das peças; "estado" diz se está no armário, disponível, reservada ou doada
CREATE TABLE IF NOT EXISTS peca (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  dono_id INTEGER NOT NULL REFERENCES utilizador(id),
  categoria_id INTEGER NOT NULL REFERENCES categoria(id),
  titulo TEXT NOT NULL,
  tamanho TEXT NOT NULL,
  estado_conservacao TEXT NOT NULL,
  descricao TEXT,
  foto TEXT,
  ultimo_uso TEXT,
  latitude REAL,
  longitude REAL,
  estado TEXT NOT NULL DEFAULT 'no_armario'
    CHECK (estado IN ('no_armario','disponivel','reservada','doada'))
);

-- Tabela dos pedidos de doação; um recetor só pede cada peça uma vez
CREATE TABLE IF NOT EXISTS pedido (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  peca_id INTEGER NOT NULL REFERENCES peca(id),
  recetor_id INTEGER NOT NULL REFERENCES utilizador(id),
  data TEXT NOT NULL DEFAULT (datetime('now')),
  estado TEXT NOT NULL DEFAULT 'pendente'
    CHECK (estado IN ('pendente','aceite','recusado','concluido')),
  entrega_confirmada INTEGER NOT NULL DEFAULT 0,
  rececao_confirmada INTEGER NOT NULL DEFAULT 0,
  UNIQUE (peca_id, recetor_id)
);
