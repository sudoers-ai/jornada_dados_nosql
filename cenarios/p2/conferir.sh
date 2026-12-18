# p2: o produto ficou leve, as avaliacoes estao todas em avaliacoes (com indice) e o resto nao mudou
precisa_no_ar mongodb
read -r x n soma tam < "$ESTADO/p2.produto"
IFS= read -r -d '' js <<'JS'
const X = __X__, N = __N__, S = __S__, TOP = '__TOP__', OUTROS = '__OUTROS__';
const kb = b => (b / 1024).toFixed(0) + ' KB', mb = b => (b / 1048576).toFixed(1) + ' MB';
const p = db.produtos.aggregate([{$match: {_id: X}}, {$project: {tam: {$bsonSize: '$$ROOT'}, avaliacao: 1,
  n: {$size: {$ifNull: ['$reviews', []]}}}}]).toArray()[0];
if (!p) { print('F o produto ' + X + ' sumiu do catálogo: ele precisa continuar lá'); quit(); }
// 1. o documento do produto
if (p.n <= 20 && p.tam < 1048576) print('P o produto ficou leve: ' + p.n + ' avaliações embutidas, ' + kb(p.tam));
else print('F o produto ' + X + ' ainda tem ' + p.n + ' avaliações embutidas (' + mb(p.tam) + '): a página continua lendo tudo de uma vez');
// 2. as 20 mais recentes ficam no produto
let datas = '';
if (p.n <= 20) datas = (db.produtos.findOne({_id: X}, {'reviews.created_at': 1}).reviews || [])
  .map(r => r.created_at instanceof Date ? r.created_at.getTime() : 0).sort((a, b) => b - a).join(',');
print(datas === TOP ? 'P no produto ficaram as 20 avaliações mais recentes, as que a página mostra'
                    : 'F no produto precisam ficar as 20 avaliações mais recentes (a página mostra essas sem ir a outra coleção)');
// 3. todas em avaliacoes, uma por documento
const tem = db.getCollectionNames().includes('avaliacoes');
if (!tem) print('F não existe a coleção avaliacoes: as avaliações do produto precisam ficar à parte, uma por documento');
else {
  const a = db.avaliacoes.aggregate([{$match: {id_produto: X}}, {$group: {_id: null, n: {$sum: 1}, soma: {$sum: '$nota'},
    datas: {$addToSet: '$created_at'}}}, {$project: {n: 1, soma: 1, d: {$size: '$datas'}}}], {allowDiskUse: true}).toArray()[0]
    || {n: 0, soma: 0, d: 0};
  a.n = Number(a.n); a.soma = Number(a.soma); a.d = Number(a.d);
  if (a.n === N && a.d === N && a.soma === S) print('P as ' + N + ' avaliações estão em avaliacoes, uma por documento, com o id_produto');
  else if (a.d < N) print('F em avaliacoes há ' + a.d + ' avaliações do produto ' + X + ' (com id_produto: ' + X + '); eram ' + N + ': nenhuma pode se perder');
  else if (a.n > N) print('F em avaliacoes há ' + (a.n - N) + ' avaliações repetidas do produto ' + X + ': cada uma entra uma vez só');
  else print('F as avaliações do produto ' + X + ' em avaliacoes não batem com as originais (a nota de alguma mudou?)');
  // 4. a lista "ver mais" usa indice
  const plano = EJSON.stringify(db.avaliacoes.find({id_produto: X}).sort({created_at: -1}).skip(20).limit(20)
    .explain('queryPlanner').queryPlanner.winningPlan);
  if (plano.includes('"COLLSCAN"')) print('F a lista "ver mais" ainda varre a coleção avaliacoes inteira (COLLSCAN): falta um índice');
  else if (plano.includes('"stage":"SORT"')) print('F a lista "ver mais" ainda ordena na memória (estágio SORT): o índice precisa entregar a ordem das datas');
  else print('P a lista "ver mais" usa um índice, já na ordem das datas');
}
// 5. a nota continua contando todas
const av = p.avaliacao || {}; av.qtde = av.qtde == null ? av.qtde : Number(av.qtde);
const media = Math.round(100 * S / N) / 100;
if (av.qtde === N && Math.abs((av.media || 0) - media) < 0.005) print('P a nota do produto continua contando as ' + N + ' avaliações');
else print('F avaliacao.qtde do produto é ' + av.qtde + ' (média ' + av.media + '), mas ele tem ' + N + ' avaliações (média ' + media + '): a nota conta todas');
// 6. os outros produtos
const outros = db.produtos.aggregate([{$match: {_id: {$ne: X}}}, {$sort: {_id: 1}}, {$project: {s: {$concat: [
  {$toString: '$_id'}, ':', {$toString: {$size: {$ifNull: ['$reviews', []]}}}, ':', {$ifNull: [{$toString: '$avaliacao.qtde'}, '-']}, ':',
  {$ifNull: [{$toString: '$avaliacao.media'}, '-']}, ':', {$toString: '$valor_unit'}]}}}]).toArray().map(d => d.s).join(',');
print(outros === OUTROS ? 'P os outros produtos não mudaram' : 'F mudaram outros produtos: só o campeão de vendas estava com problema');
print('FIM');
JS
js=${js//__X__/$x}; js=${js//__N__/$n}; js=${js//__S__/$soma}; js=${js//__TOP__/$(cat "$ESTADO/p2.top")}
r=$(mongo_js "${js//__OUTROS__/$(cat "$ESTADO/p2.outros")}")
echo "$r" | grep -qx FIM || falhou "a conferência não terminou: o MongoDB não respondeu ou deu erro (make status)"
while read -r s msg; do
  case "$s" in P) passou "$msg" ;; F) falhou "$msg" ;; esac
done <<< "$r"
