// Importa a função que cria a aplicação Express
const { createApp } = require('./app');
// Porta onde a API vai ouvir (3000 se não estiver definida)
const port = process.env.PORT || 3000;
// Arranca o servidor e mostra o endereço na consola
createApp().listen(port, () => console.log(`API do Armário Consciente em http://localhost:${port}/api`));
