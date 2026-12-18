# p1: a "faxina" tira o indice da busca do site, e o profiler guarda as buscas (com o plano ruim)
precisa_no_ar mongodb
{ [ -f "$ESTADO/p1.variantes" ] || [ -f "$ESTADO/p1.faxina" ]; } && . cenarios/p1/desfazer.sh
[ "$(mongo_js 'print(db.produtos.countDocuments({}) > 0)')" = true ] || recusa "O MongoDB está vazio. Este chamado vem depois da etapa 2: make seed-mongo (e confira com make conferir e=2)"
IFS= read -r -d '' js <<'JS'
const TRILHA = ['{"categoria":1}', '{"valor_unit":1}', '{"avaliacao.media":-1}', '{"atributos.voltagem":1}', '{"atributos.autor":1}'];
const idx = db.produtos.getIndexes();
const chaves = idx.map(i => JSON.stringify(i.key));
const faltam = TRILHA.filter(k => !chaves.includes(k));
if (!idx.some(i => i.key._fts === 'text')) faltam.push('o de texto');
if (faltam.length) { print('FALTA ' + faltam.join(' ')); quit(); }
// a faxina: sai todo indice que nao e da trilha e passa pela categoria (os outros ficam)
const tirados = idx.filter(i => i.name !== '_id_' && !TRILHA.includes(JSON.stringify(i.key))
  && i.key._fts !== 'text' && JSON.stringify(i.key).includes('categoria'));
for (const i of tirados) db.produtos.dropIndex(i.name);
print('FAXINA ' + Buffer.from(EJSON.stringify(tirados, {relaxed: false})).toString('base64'));
// as buscas: categorias e faixas de preco que devolvem de 3 a 10 produtos ativos (sem bater no limit).
// A primeira pega pelo menos um produto inativo na faixa: um indice sem o campo ativo le esse a mais.
const precosAtivos = c => db.produtos.find({categoria: c, ativo: true}, {valor_unit: 1}).toArray().map(p => p.valor_unit).sort((a, b) => a - b);
const conta = (c, ativo, lo, hi) => db.produtos.countDocuments({categoria: c, ativo: ativo, valor_unit: {$gte: lo, $lte: hi}});
const vs = [];
for (const p of db.produtos.find({ativo: false}, {categoria: 1, valor_unit: 1}).toArray().sort(() => Math.random() - 0.5)) {
  const precos = precosAtivos(p.categoria);
  if (precos.length < 6) continue;
  const abaixo = precos.filter(x => x <= p.valor_unit).length;
  for (let t = 0; t < 30; t++) {
    const i = Math.max(0, abaixo - 1 - Math.floor(Math.random() * 6));
    const j = Math.min(precos.length - 1, abaixo + Math.floor(Math.random() * 6));
    const lo = Math.floor(Math.min(precos[i], p.valor_unit)), hi = Math.ceil(Math.max(precos[j], p.valor_unit));
    const n = conta(p.categoria, true, lo, hi);
    if (n >= 3 && n <= 10 && conta(p.categoria, false, lo, hi) >= 1) { vs.push({c: p.categoria, lo, hi}); break; }
  }
  if (vs.length) break;
}
// as outras (e a primeira, se nenhuma categoria tiver inativo que caiba numa faixa assim)
for (const c of db.produtos.distinct('categoria').sort(() => Math.random() - 0.5)) {
  if (vs.length === 4) break;
  if (vs.some(v => v.c === c)) continue;
  const precos = precosAtivos(c);
  if (precos.length < 6) continue;
  for (let t = 0; t < 30; t++) {
    const i = Math.floor(Math.random() * (precos.length - 3));
    const j = Math.min(precos.length - 1, i + 2 + Math.floor(Math.random() * 8));
    const lo = Math.floor(precos[i]), hi = Math.ceil(precos[j]);
    const n = conta(c, true, lo, hi);
    if (n >= 3 && n <= 10) { vs.push({c, lo, hi}); break; }
  }
}
const busca = v => db.produtos.find({categoria: v.c, ativo: true, valor_unit: {$gte: v.lo, $lte: v.hi}},
  {descricao: 1, valor_unit: 1, 'avaliacao.media': 1}).sort({'avaliacao.media': -1}).limit(12);
// o profiler pega tres buscas, do jeito que o site faz
db.setProfilingLevel(0); db.system.profile.drop(); db.setProfilingLevel(2);
for (const v of vs.slice(0, 3)) busca(v).comment('site: busca de produtos').toArray();
db.setProfilingLevel(0);
for (const v of vs) print('V ' + v.c + ' ' + v.lo + ' ' + v.hi + ' ' + busca(v).toArray().map(d => d._id).sort((a, b) => a - b).join(','));
print('N ' + db.produtos.countDocuments({}));
JS
r=$(mongo_js "$js")
falta=$(echo "$r" | sed -n 's/^FALTA //p')
[ -z "$falta" ] || recusa "Falta índice da etapa 2 em produtos ($falta). Recarregue: make seed-mongo"
echo "$r" | sed -n 's/^FAXINA //p' > "$ESTADO/p1.faxina"
echo "$r" | sed -n 's/^V //p' > "$ESTADO/p1.variantes"
echo "$r" | sed -n 's/^N //p' > "$ESTADO/p1.contagem"
{ [ -s "$ESTADO/p1.faxina" ] && [ "$(grep -c . "$ESTADO/p1.variantes")" -ge 3 ]; } || recusa "Não consegui preparar as buscas no MongoDB. Ele está populado? (make conferir e=2)"
echo -e "  O profiler guardou as buscas do site em ${N}db.system.profile${F}."
