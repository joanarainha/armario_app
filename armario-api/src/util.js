// Erro com um estado HTTP (404, 403, ...) para enviar à app
class HttpError extends Error {
  constructor(status, message) { super(message); this.status = status; }
}
// Atalho para lançar esse erro
const fail = (status, message) => { throw new HttpError(status, message); };

// Arredonda a ~500 m (0,005 graus) para nunca guardar nem mostrar a morada exata (RNF02).
// Arredonda a coordenada a cerca de 500 m
const roundCoord = v => Math.round(v / 0.005) * 0.005;
// Devolve o valor limpo com 3 casas decimais
const cleanCoord = v => Number(roundCoord(v).toFixed(3));

// Confirma que a latitude e a longitude são números válidos
function validCoords(lat, lng) {
  return typeof lat === 'number' && typeof lng === 'number' &&
    lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
}

// Calcula a distância em km entre dois pontos (fórmula de Haversine)
function distanceKm(lat1, lng1, lat2, lng2) {
  const R = 6371, rad = d => d * Math.PI / 180;
  const a = Math.sin(rad(lat2 - lat1) / 2) ** 2 +
    Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(rad(lng2 - lng1) / 2) ** 2;
  return 2 * R * Math.asin(Math.sqrt(a));
}

// Converte um valor para verdadeiro/falso
const bool = v => !!v;
// Exporta as funções
module.exports = { HttpError, fail, roundCoord, cleanCoord, validCoords, distanceKm, bool };
