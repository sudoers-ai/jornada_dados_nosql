# p2: devolve o produto como era e tira de avaliacoes as avaliacoes dele (a colecao sai, se ficar vazia)
if [ -f "$ESTADO/p2.original" ]; then
  IFS= read -r -d '' js <<'JS'
const d = EJSON.parse(Buffer.from('__B64__', 'base64').toString());
db.produtos.replaceOne({_id: d._id}, d, {upsert: true});
if (db.getCollectionNames().includes('avaliacoes')) {
  db.avaliacoes.deleteMany({id_produto: d._id});
  if (db.avaliacoes.countDocuments({}) === 0) db.avaliacoes.drop();
}
print('ok');
JS
  [ "$(mongo_js "${js//__B64__/$(cat "$ESTADO/p2.original")}")" = ok ] && rm -f "$ESTADO/p2.original"
fi
[ -f "$ESTADO/p2.original" ] || rm -f "$ESTADO/p2.produto"
rm -f "$ESTADO/p2.top" "$ESTADO/p2.outros"
