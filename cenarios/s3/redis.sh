# s3: as pecas do chamado no Redis (a queda, a foto de antes, a comparacao com o MongoDB)

# as linhas "tipo<TAB>campo<TAB>..." viram os argumentos de um EVAL (bash 3.2: sem mapfile)
s3_eval() {   # s3_eval <lua>  (as linhas chegam pela entrada)
  local lua="$1" linha campos args=()
  while IFS= read -r linha; do
    [ -n "$linha" ] || continue
    IFS=$'\t' read -r -a campos <<< "$linha"
    args+=("${campos[@]}")
  done
  redis_cmd EVAL "$lua" 0 ${args[@]+"${args[@]}"}
}

# a queda: N pedidos (de "recentes" ou de "todos"); metade nao entrou no Redis, metade entrou duas vezes;
# e o Redis perdeu uma chave de faturamento inteira e um produto do ranking
s3_provocar() {
  mongo_js "
    const n = $1;
    let ps = '$2' === 'recentes'
      ? db.pedidos.find({}, {dt_venda: 1, valor_total: 1, itens: 1}).sort({dt_venda: -1}).limit(80).toArray()
      : db.pedidos.aggregate([{\$sample: {size: 300}}]).toArray();
    ps = ps.map(p => [Math.random(), p]).sort((a, b) => a[0] - b[0]).map(x => x[1]).slice(0, n);
    const out = [];
    ps.forEach((p, i) => {
      const s = i % 2 === 0 ? -1 : 1, dia = p.dt_venda.toISOString().slice(0, 10);
      out.push(['I', 'metrica:pedidos:' + dia, s].join('\t'));
      out.push(['F', 'metrica:faturamento:' + dia, s * p.valor_total].join('\t'));
      p.itens.forEach(it => {
        out.push(['Z', 'rank:produtos', 'produto:' + it.id_produto, s * it.qtde].join('\t'));
        out.push(['Z', 'rank:categoria:' + it.categoria, 'produto:' + it.id_produto, s * it.qtde].join('\t'));
      });
    });
    out.push(['D', 'metrica:faturamento:' + ps[0].dt_venda.toISOString().slice(0, 10)].join('\t'));
    out.push(['R', 'rank:produtos', 'produto:' + ps[1].itens[0].id_produto].join('\t'));
    print(out.join('\n'));
  " | s3_eval "local i = 1
    while i <= #ARGV do
      local t = ARGV[i]
      if t == 'Z' then redis.call('ZINCRBY', ARGV[i+1], ARGV[i+3], ARGV[i+2]) i = i + 4
      elseif t == 'I' then redis.call('INCRBY', ARGV[i+1], ARGV[i+2]) i = i + 3
      elseif t == 'F' then redis.call('INCRBYFLOAT', ARGV[i+1], ARGV[i+2]) i = i + 3
      elseif t == 'D' then redis.call('DEL', ARGV[i+1]) i = i + 2
      elseif t == 'R' then redis.call('ZREM', ARGV[i+1], ARGV[i+2]) i = i + 3
      else i = i + 1 end
    end
    return 'ok'" >/dev/null
}

# a foto do ranking e das metricas de antes do chamado (o desfazer devolve)
s3_guardar() {
  redis_cmd EVAL "local out = {}
    local function z(k)
      local v = redis.call('ZRANGE', k, 0, -1, 'WITHSCORES')
      for j = 1, #v, 2 do out[#out+1] = 'Z' .. '\t' .. k .. '\t' .. v[j] .. '\t' .. v[j+1] end
    end
    z('rank:produtos')
    for _, k in ipairs(redis.call('KEYS', 'rank:categoria:*')) do z(k) end
    for _, p in ipairs({'metrica:pedidos:*', 'metrica:faturamento:*'}) do
      for _, k in ipairs(redis.call('KEYS', p)) do out[#out+1] = 'S' .. '\t' .. k .. '\t' .. redis.call('GET', k) end
    end
    return out" 0
}
s3_restaurar() {
  s3_eval "for _, p in ipairs({'rank:produtos', 'rank:categoria:*', 'metrica:pedidos:*', 'metrica:faturamento:*'}) do
      for _, k in ipairs(redis.call('KEYS', p)) do redis.call('DEL', k) end
    end
    local i = 1
    while i <= #ARGV do
      if ARGV[i] == 'Z' then redis.call('ZADD', ARGV[i+1], ARGV[i+3], ARGV[i+2]) i = i + 4
      else redis.call('SET', ARGV[i+1], ARGV[i+2]) i = i + 3 end
    end
    return 'ok'" < "$ESTADO/s3.guarda" >/dev/null
}

# o que o MongoDB diz, chave por chave, contra o Redis: devolve as diferencas, "chave|membro|certo|redis"
s3_diferencas() {
  mongo_js "
    const prod = {}, cat = {}, ped = {}, fat = {};
    db.pedidos.find({}, {dt_venda: 1, valor_total: 1, itens: 1}).forEach(p => {
      const dia = p.dt_venda.toISOString().slice(0, 10);
      ped[dia] = (ped[dia] || 0) + 1; fat[dia] = (fat[dia] || 0) + p.valor_total;
      p.itens.forEach(it => {
        const m = 'produto:' + it.id_produto, k = 'rank:categoria:' + it.categoria;
        prod[m] = (prod[m] || 0) + it.qtde;
        cat[k] = cat[k] || {}; cat[k][m] = (cat[k][m] || 0) + it.qtde;
      });
    });
    const out = [];
    for (const m in prod) out.push(['Z', 'rank:produtos', m, prod[m]].join('\t'));
    out.push(['C', 'rank:produtos', Object.keys(prod).length].join('\t'));
    for (const k in cat) {
      for (const m in cat[k]) out.push(['Z', k, m, cat[k][m]].join('\t'));
      out.push(['C', k, Object.keys(cat[k]).length].join('\t'));
    }
    for (const d in ped) {
      out.push(['I', 'metrica:pedidos:' + d, ped[d]].join('\t'));
      out.push(['F', 'metrica:faturamento:' + d, fat[d]].join('\t'));
    }
    print(out.join('\n'));
  " | s3_eval "local e, i = {}, 1
    local function dif(a, b, tol) local x = tonumber(a) return (not x) or math.abs(x - tonumber(b)) > tol end
    while i <= #ARGV do
      local t, k = ARGV[i], ARGV[i+1]
      if t == 'Z' then
        local s = redis.call('ZSCORE', k, ARGV[i+2])
        if dif(s, ARGV[i+3], 0.001) then e[#e+1] = k .. '|' .. ARGV[i+2] .. '|' .. ARGV[i+3] .. '|' .. (s or 'nada') end
        i = i + 4
      elseif t == 'C' then
        local n = redis.call('ZCARD', k)
        if n > tonumber(ARGV[i+2]) then e[#e+1] = k .. '|(membros)|' .. ARGV[i+2] .. '|' .. n end
        i = i + 3
      else
        local v = redis.call('GET', k)
        if dif(v, ARGV[i+2], t == 'I' and 0.001 or 0.011) then e[#e+1] = k .. '||' .. ARGV[i+2] .. '|' .. (v or 'nada') end
        i = i + 3
      end
    end
    return e"
}

# o resto do Redis: quantas chaves de cada familia que a rotina nao deve tocar
s3_resto() {
  redis_cmd EVAL "local r = {}
    for _, p in ipairs({'pessoa:*', 'produto:*', 'device:*', 'hll:*', 'metrica:fraude*'}) do r[#r+1] = p .. '=' .. #redis.call('KEYS', p) end
    r[#r+1] = 'stream:fraude=' .. redis.call('XLEN', 'stream:fraude')
    r[#r+1] = 'geo:pedidos=' .. redis.call('ZCARD', 'geo:pedidos')
    return table.concat(r, ' ')" 0
}
