# p1: a busca do site usa um indice do comeco ao fim, devolve o mesmo e os indices da trilha continuam la
precisa_no_ar mongodb
vs=$(awk '{ printf "%s{c: \"%s\", lo: %s, hi: %s, ids: \"%s\"}", (NR > 1 ? ", " : ""), $1, $2, $3, $4 }' "$ESTADO/p1.variantes")
IFS= read -r -d '' js <<'JS'
const vs = [__VS__], N = __N__;
const TRILHA = ['{"categoria":1}', '{"valor_unit":1}', '{"avaliacao.media":-1}', '{"atributos.voltagem":1}', '{"atributos.autor":1}'];
const varre = [], ordena = [], le = [], muda = [];
for (const v of vs) {
  const busca = () => db.produtos.find({categoria: v.c, ativo: true, valor_unit: {$gte: v.lo, $lte: v.hi}},
    {descricao: 1, valor_unit: 1, 'avaliacao.media': 1}).sort({'avaliacao.media': -1}).limit(12);
  const e = busca().explain('executionStats');
  const plano = EJSON.stringify(e.queryPlanner.winningPlan);
  if (plano.includes('"COLLSCAN"')) varre.push(v.c);
  if (plano.includes('"stage":"SORT"')) ordena.push(v.c);
  const s = e.executionStats;
  if (s.totalDocsExamined > s.nReturned) le.push(v.c + ', lê ' + s.totalDocsExamined + ' documentos para devolver ' + s.nReturned);
  if (busca().toArray().map(d => d._id).sort((a, b) => a - b).join(',') !== v.ids) muda.push(v.c);
}
print(varre.length ? 'F a busca ainda varre a coleção inteira (COLLSCAN) em ' + varre.join(', ')
                   : 'P nenhuma das ' + vs.length + ' buscas varre a coleção');
print(ordena.length ? 'F a busca ainda ordena na memória (estágio SORT) em ' + ordena.join(', ') + ': a ordem por avaliacao.media precisa vir do índice'
                    : 'P a ordem vem do índice: nenhuma busca ordena na memória');
print(le.length ? 'F o índice ainda não resolve o filtro inteiro (em ' + le[0] + ')'
                : 'P cada busca só lê os documentos que devolve');
print(muda.length ? 'F a busca devolve outros produtos em ' + muda.join(', ') + ': os resultados precisam continuar os mesmos'
                  : 'P os resultados são os mesmos de antes');
const idx = db.produtos.getIndexes(), chaves = idx.map(i => JSON.stringify(i.key));
const sumiram = TRILHA.filter(k => !chaves.includes(k));
if (!idx.some(i => i.key._fts === 'text')) sumiram.push('o de texto (reviews.comentario)');
print(sumiram.length ? 'F sumiu índice que já existia: ' + sumiram.join(', ') + '. Ele continua em uso (mongodb/consultas.js): crie de novo'
                     : 'P os índices que já existiam continuam lá');
const n = db.produtos.countDocuments({});
print(n === N ? 'P os ' + N + ' produtos continuam lá' : 'F a coleção produtos tinha ' + N + ' documentos e agora tem ' + n);
print('FIM');
JS
js=${js//__VS__/$vs}
r=$(mongo_js "${js//__N__/$(cat "$ESTADO/p1.contagem")}")
echo "$r" | grep -qx FIM || falhou "a conferência não terminou: o MongoDB não respondeu ou deu erro (make status)"
while read -r s msg; do
  case "$s" in P) passou "$msg" ;; F) falhou "$msg" ;; esac
done <<< "$r"
