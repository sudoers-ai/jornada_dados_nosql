# p2: o campeao de vendas ganha dezenas de milhares de avaliacoes embutidas, ate encostar no teto de 16 MB
precisa_no_ar mongodb
[ -f "$ESTADO/p2.produto" ] && . cenarios/p2/desfazer.sh
[ "$(mongo_js 'print(db.pedidos.countDocuments({}) > 0)')" = true ] || recusa "O MongoDB está vazio. Este chamado vem depois da etapa 2: make seed-mongo (e confira com make conferir e=2)"
IFS= read -r -d '' js <<'JS'
const CORTE = new Date('2026-03-01T00:00:00Z'), LIM = 16 * 1024 * 1024, FOLGA = 64;
const top = db.pedidos.aggregate([{$unwind: '$itens'}, {$group: {_id: '$itens.id_produto', u: {$sum: '$itens.qtde'}}},
  {$sort: {u: -1, _id: 1}}, {$limit: 1}]).toArray()[0];
const X = top._id, orig = db.produtos.findOne({_id: X});
if (!orig || !Array.isArray(orig.reviews) || orig.reviews.length > 20) { print('GRANDE ' + X); quit(); }
print('ORIGINAL ' + Buffer.from(EJSON.stringify(orig, {relaxed: false})).toString('base64'));
// o chamado comeca sem copia nenhuma do produto em avaliacoes (de uma vez anterior do chamado)
if (db.getCollectionNames().includes('avaliacoes')) db.avaliacoes.deleteMany({id_produto: X});
// as mesmas frases do gerador
const FR = {
  5: ['Produto excelente, superou minhas expectativas.', 'Entrega rapida e produto de otima qualidade.', 'Recomendo demais, custo beneficio imbativel.', 'Perfeito, exatamente como descrito no anuncio.', 'Melhor compra que fiz esse ano, qualidade impecavel.'],
  4: ['Bom produto, entrega dentro do prazo.', 'Gostei bastante, so a embalagem que veio amassada.', 'Atende bem ao que promete, recomendo.', 'Qualidade boa pelo preco pago.', 'Produto bom, mas o manual poderia ser mais claro.'],
  3: ['Produto mediano, nada excepcional.', 'Cumpre o basico, mas esperava mais pelo preco.', 'Entrega demorou, produto e razoavel.', 'Serve, mas o acabamento deixa a desejar.', 'Nem bom nem ruim, e o que da pra pagar.'],
  2: ['Produto fraco, qualidade abaixo do esperado.', 'Chegou com defeito, tive que acionar a garantia.', 'Nao recomendo, material muito fragil.', 'Demorou muito para chegar e veio errado.', 'Decepcionante, a foto nao corresponde ao produto.'],
  1: ['Pessimo, nao funcionou de jeito nenhum.', 'Produto quebrou no primeiro uso, dinheiro jogado fora.', 'Nunca chegou, tive que pedir reembolso.', 'Horrivel, propaganda enganosa total.', 'Pior compra da minha vida, fujam desse produto.']};
const TI = {5: ['Excelente!', 'Muito satisfeito', 'Recomendo', 'Nota 10', 'Perfeito'], 4: ['Bom produto', 'Gostei', 'Vale a pena', 'Cumpre o prometido', 'Satisfeito'],
  3: ['Razoavel', 'Mediano', 'Da pro gasto', 'Esperava mais', 'Ok'], 2: ['Deixou a desejar', 'Nao gostei', 'Fraco', 'Problemas na entrega', 'Decepcionou'],
  1: ['Pessimo', 'Nao comprem', 'Terrivel', 'Dinheiro perdido', 'Fuja']};
const PESOS = [].concat(Array(5).fill(1), Array(8).fill(2), Array(15).fill(3), Array(32).fill(4), Array(40).fill(5));
const sorteio = l => l[Math.floor(Math.random() * l.length)];
// avaliacoes antigas (antes do recorte do gerador), da mais nova para a mais velha, ate encostar no teto
const revs = orig.reviews.slice();
const doc = Object.assign({}, orig, {avaliacao: {qtde: 0, media: 0.5}, reviews: []});
let tam = bsonsize(doc) + revs.reduce((s, r, i) => s + 2 + String(i).length + bsonsize(r), 0);
let t = CORTE.getTime() - 60000;
for (;;) {
  const nota = sorteio(PESOS), um = sorteio(FR[nota]), dois = sorteio(FR[nota]);
  const r = {id_pessoa: 2 + Math.floor(Math.random() * 499), id_pedido: null, nota: nota, titulo: sorteio(TI[nota]),
             comentario: Math.random() < 0.5 || um === dois ? um : um + ' ' + dois,
             compra_verificada: Math.random() < 0.7, created_at: new Date(t)};
  const mais = 2 + String(revs.length).length + bsonsize(r);
  if (tam + mais > LIM - FOLGA - 200) break;
  revs.push(r); tam += mais; t -= 60000 * (5 + Math.floor(Math.random() * 40));
}
const soma = revs.reduce((s, r) => s + r.nota, 0);
doc.reviews = revs;
doc.avaliacao = {qtde: revs.length, media: Math.round(100 * soma / revs.length) / 100};
// completa o comentario da ultima ate sobrarem FOLGA bytes: nenhuma avaliacao nova cabe
const ult = revs[revs.length - 1], falta = LIM - FOLGA - bsonsize(doc);
if (falta > 0) ult.comentario = (ult.comentario + ' ' + FR[ult.nota].join(' ').repeat(3)).slice(0, ult.comentario.length + falta);
db.produtos.replaceOne({_id: X}, doc);
const datas = revs.map(r => r.created_at.getTime()).sort((a, b) => b - a).slice(0, 20).join(',');
const outros = db.produtos.aggregate([{$match: {_id: {$ne: X}}}, {$sort: {_id: 1}}, {$project: {s: {$concat: [
  {$toString: '$_id'}, ':', {$toString: {$size: {$ifNull: ['$reviews', []]}}}, ':', {$ifNull: [{$toString: '$avaliacao.qtde'}, '-']}, ':',
  {$ifNull: [{$toString: '$avaliacao.media'}, '-']}, ':', {$toString: '$valor_unit'}]}}}]).toArray().map(d => d.s).join(',');
print('PRODUTO ' + X + ' ' + revs.length + ' ' + soma + ' ' + db.produtos.aggregate([{$match: {_id: X}}, {$project: {t: {$bsonSize: '$$ROOT'}}}]).toArray()[0].t);
print('NOME ' + orig.descricao);
print('TOP ' + datas);
print('OUTROS ' + outros);
JS
r=$(mongo_js "$js")
x=$(echo "$r" | sed -n 's/^GRANDE //p')
[ -z "$x" ] || recusa "O produto $x já está com avaliações demais. Recarregue o MongoDB (make seed-mongo) e abra de novo."
echo "$r" | sed -n 's/^ORIGINAL //p' > "$ESTADO/p2.original"
echo "$r" | sed -n 's/^TOP //p' > "$ESTADO/p2.top"
echo "$r" | sed -n 's/^OUTROS //p' > "$ESTADO/p2.outros"
linha=$(echo "$r" | sed -n 's/^PRODUTO //p')
{ [ -n "$linha" ] && [ -s "$ESTADO/p2.original" ]; } || { rm -f "$ESTADO/p2.original"; recusa "Não consegui preparar o produto no MongoDB. Ele está populado? (make conferir e=2)"; }
echo "$linha" > "$ESTADO/p2.produto"
set -- $linha
nome=$(echo "$r" | sed -n 's/^NOME //p')
entregar chamados/p2.txt "Chamado p2: a página do campeão de vendas não abre
produto: id $1 ($nome)"
echo -e "  O produto do chamado: ${N}id $1 ($nome)${F}  (também em chamados/p2.txt)"
