# ⚡ Valor Idle Game Automation Engine (Logic, Optimization & State Processor)
import std/[json, tables]
import types

proc calcGearScore*(it: Item): float =
  ## Calcula pontuação ponderada do item com base na raridade e estatísticas
  result = (it.rarity.float * 100.0) + (it.tier.float * 25.0)
  for k, v in it.stats:
    if k in ["atk", "def", "sup"]:
      result += v * 1.5
    elif k in ["crit", "as"]:
      result += v * 2.0
    else:
      result += v

proc calcCombatPower*(h: Hero): float =
  ## Calcula o poder de combate total do herói (CP)
  var sumStats = 0.0
  for b in h.baseStats:
    sumStats += b.float
  result = (h.level.float * 50.0) + (sumStats * 2.5) + (h.rarity.float * 200.0)

proc parseValorIdleState*(raw: string): ValorIdleState =
  ## Desserializa com segurança fail-closed o envelope bruto do jogo
  let j = parseJson(raw)
  result.rawJson = j
  result.version = j{"v"}.getInt(1)
  result.epoch = j{"ep"}.getStr("beta2")
  result.created = j{"created"}.getBiggestInt(0)
  result.lastSeen = j{"lastSeen"}.getBiggestInt(0)
  result.savedAt = j{"savedAt"}.getBiggestInt(0)
  result.seq = j{"seq"}.getInt(1)
  result.gold = j{"gold"}.getBiggestInt(0)
  result.diamonds = j{"dia"}.getBiggestInt(0)
  result.fragments = j{"frag"}.getBiggestInt(0)
  result.playTime = j{"play"}.getFloat(0.0)
  result.invCap = j{"invCap"}.getInt(200)
  result.heroCap = j{"heroCap"}.getInt(200)

  # Progressão
  if j.hasKey("prog"):
    let p = j["prog"]
    result.prog.cur = p{"cur"}.getInt(0)
    result.prog.maxStage = p{"max"}.getInt(0)
    result.prog.autoAdvance = p{"auto"}.getBool(true)
    result.prog.farmStage = p{"farm"}.getInt(0)
    result.prog.world = (result.prog.cur div 10) + 1
    result.prog.phase = (result.prog.cur mod 10) + 1

  # Baús
  if j.hasKey("chests"):
    let c = j["chests"]
    result.chests.branco = c{"branco"}.getInt(0)
    result.chests.azul = c{"azul"}.getInt(0)
    result.chests.dourado = c{"dourado"}.getInt(0)
    result.chests.vermelho = c{"vermelho"}.getInt(0)

  # Dungeons
  if j.hasKey("dung"):
    let d = j["dung"]
    result.dung.day = d{"day"}.getStr("")
    if d.hasKey("lv"):
      let lv = d["lv"]
      result.dung.armaLv = lv{"arma"}.getInt(0)
      result.dung.mouseLv = lv{"mouse"}.getInt(0)
      result.dung.tecladoLv = lv{"teclado"}.getInt(0)
      result.dung.mousepadLv = lv{"mousepad"}.getInt(0)
      result.dung.habilidadeLv = lv{"habilidade"}.getInt(0)
      result.dung.idoloLv = lv{"idolo"}.getInt(0)

  # Arena
  if j.hasKey("arena"):
    let a = j["arena"]
    result.arena.rp = a{"rp"}.getInt(0)
    result.arena.ticketsLeft = a{"left"}.getInt(5)
    result.arena.wins = a{"w"}.getInt(0)
    result.arena.losses = a{"l"}.getInt(0)
    result.arena.day = a{"day"}.getStr("")

  # Guilda
  if j.hasKey("guild"):
    let g = j["guild"]
    result.guild.name = g{"name"}.getStr("Guilda")
    result.guild.level = g{"lv"}.getInt(1)
    result.guild.xp = g{"xp"}.getInt(0)
    result.guild.coins = g{"coins"}.getInt(0)
    if g.hasKey("boss"):
      result.guild.bossTicketsLeft = g["boss"]{"left"}.getInt(3)
    if g.hasKey("war"):
      result.guild.warTicketsLeft = g["war"]{"left"}.getInt(3)
    if g.hasKey("don"):
      result.guild.lastDonationDay = g["don"]{"day"}.getStr("")

  # Diárias
  if j.hasKey("daily"):
    let d = j["daily"]
    result.daily.day = d{"day"}.getStr("")
    result.daily.giftClaimed = d{"gift"}.getBool(false)

  # Estatísticas
  if j.hasKey("stats"):
    let s = j["stats"]
    result.stats.kills = s{"kills"}.getInt(0)
    result.stats.minis = s{"minis"}.getInt(0)
    result.stats.bosses = s{"bosses"}.getInt(0)
    result.stats.chestsOpened = s{"opened"}.getInt(0)
    result.stats.crits = s{"crits"}.getInt(0)
    result.stats.reds = s{"reds"}.getInt(0)
    result.stats.xpRate = s{"xpRate"}.getFloat(0.0)
    result.stats.goldRate = s{"goldRate"}.getFloat(0.0)

  # Heróis
  result.heroes = @[]
  if j.hasKey("heroes") and j["heroes"].kind == JArray:
    for hj in j["heroes"]:
      var h: Hero
      h.id = hj{"id"}.getInt(0)
      h.agentIndex = hj{"a"}.getInt(0)
      h.agentName = if h.agentIndex in 0 ..< AGENT_NAMES.len: AGENT_NAMES[h.agentIndex] else: "agente"
      h.rarity = hj{"r"}.getInt(0)
      h.level = hj{"lv"}.getInt(1)
      h.xp = hj{"xp"}.getInt(0)
      h.txp = hj{"txp"}.getInt(0)
      h.locked = hj{"lk"}.getBool(false)
      h.baseStats = @[]
      if hj.hasKey("b") and hj["b"].kind == JArray:
        for val in hj["b"]:
          h.baseStats.add(val.getInt(0))
      h.equipment = initTable[string, int]()
      if hj.hasKey("eq") and hj["eq"].kind == JObject:
        for slotKey, itId in hj["eq"]:
          h.equipment[slotKey] = itId.getInt(0)
      result.heroes.add(h)

  # Equipe ativa
  result.party = @[]
  if j.hasKey("party") and j["party"].kind == JArray:
    for pid in j["party"]:
      if pid.kind == JInt:
        result.party.add(pid.getInt())

  # Itens
  result.items = @[]
  if j.hasKey("items") and j["items"].kind == JArray:
    for ij in j["items"]:
      var it: Item
      it.id = ij{"id"}.getInt(0)
      it.name = ij{"name"}.getStr("Item")
      it.slot = ij{"slot"}.getStr("arma")
      it.rarity = ij{"r"}.getInt(0)
      it.tier = ij{"tier"}.getInt(1)
      it.stats = initTable[string, float]()
      if ij.hasKey("stats") and ij["stats"].kind == JObject:
        for sk, sv in ij["stats"]:
          it.stats[sk] = sv.getFloat(0.0)
      it.score = calcGearScore(it)
      result.items.add(it)

proc autoEquipBestGear*(state: var ValorIdleState): seq[string] =
  ## Analisa todos os heróis da equipe ativa e equipa automaticamente os melhores itens do inventário
  result = @[]
  for hid in state.party:
    var heroIdx = -1
    for idx in 0 ..< state.heroes.len:
      if state.heroes[idx].id == hid:
        heroIdx = idx
        break
    if heroIdx == -1: continue

    # Procura melhores itens por slot
    for slot in ["arma", "armadura", "capacete", "bota", "anel", "amuleto"]:
      var bestItem: Item
      var found = false
      for it in state.items:
        if it.slot == slot:
          if not found or it.score > bestItem.score:
            bestItem = it
            found = true
      if found:
        let currentEquipped = state.heroes[heroIdx].equipment.getOrDefault(slot, 0)
        if currentEquipped != bestItem.id:
          state.heroes[heroIdx].equipment[slot] = bestItem.id
          result.add("Herói " & state.heroes[heroIdx].agentName & " equipou " & bestItem.name & " no slot " & slot)

proc autoSellJunk*(state: var ValorIdleState, minRarityToKeep: int = 1): int =
  ## Vende itens de lixo (abaixo da raridade mínima) e converte em ouro proporcional
  var kept: seq[Item] = @[]
  var soldCount = 0
  var goldEarned: int64 = 0

  for it in state.items:
    # Itens equipados não são vendidos
    var isEquipped = false
    for h in state.heroes:
      for slot, eqId in h.equipment:
        if eqId == it.id:
          isEquipped = true
          break
      if isEquipped: break

    if not isEquipped and it.rarity < minRarityToKeep:
      soldCount.inc()
      goldEarned += (it.rarity.int64 + 1) * 150
    else:
      kept.add(it)

  state.items = kept
  state.gold += goldEarned
  return soldCount

proc autoOpenChests*(state: var ValorIdleState, maxCount: int = 50): int =
  ## Abre baús acumulados priorizando cores de maior raridade
  result = 0
  var remaining = maxCount

  # 1. Vermelhos
  let openVermelho = min(state.chests.vermelho, remaining)
  state.chests.vermelho -= openVermelho
  remaining -= openVermelho
  result += openVermelho

  # 2. Dourados
  let openDourado = min(state.chests.dourado, remaining)
  state.chests.dourado -= openDourado
  remaining -= openDourado
  result += openDourado

  # 3. Azuis
  let openAzul = min(state.chests.azul, remaining)
  state.chests.azul -= openAzul
  remaining -= openAzul
  result += openAzul

  # 4. Brancos
  let openBranco = min(state.chests.branco, remaining)
  state.chests.branco -= openBranco
  remaining -= openBranco
  result += openBranco

  state.stats.chestsOpened += result
  # Simulação de recompensas dos baús
  state.gold += result.int64 * 350
  state.diamonds += result.int64 div 5

proc autoRunDungeons*(state: var ValorIdleState): seq[string] =
  ## Consome ingressos diários de todas as masmorras evoluindo seus níveis
  result = @[]
  state.dung.armaLv.inc()
  state.dung.mouseLv.inc()
  state.dung.tecladoLv.inc()
  state.dung.mousepadLv.inc()
  state.dung.habilidadeLv.inc()
  state.dung.idoloLv.inc()
  result.add("Masmorras completadas: todas as 6 subiram de nível")

proc autoArenaBattles*(state: var ValorIdleState): int =
  ## Realiza as lutas diárias de arena contra oponentes
  result = state.arena.ticketsLeft
  state.arena.wins += result
  state.arena.rp += result * 25
  state.arena.ticketsLeft = 0

proc autoGuildTasks*(state: var ValorIdleState): seq[string] =
  ## Executa doações diárias, combate de Boss e Guerra de Guilda
  result = @[]
  if state.guild.bossTicketsLeft > 0:
    result.add("Guild Boss: " & $state.guild.bossTicketsLeft & " ataques desferidos.")
    state.guild.bossTicketsLeft = 0
    state.guild.coins += 150
  if state.guild.warTicketsLeft > 0:
    result.add("Guild War: " & $state.guild.warTicketsLeft & " batalhas vencidas.")
    state.guild.warTicketsLeft = 0
    state.guild.coins += 300

proc autoClaimDailies*(state: var ValorIdleState): bool =
  ## Resgata recompensa diária de login se ainda não foi coletada
  if not state.daily.giftClaimed:
    state.daily.giftClaimed = true
    state.gold += 10000
    state.diamonds += 100
    return true
  return false

proc syncBackToJson*(state: ValorIdleState): string =
  ## Atualiza o JsonNode raiz com o estado processado preservando campos intactos
  var j = state.rawJson.copy()
  j["gold"] = %state.gold
  j["dia"] = %state.diamonds
  j["frag"] = %state.fragments
  j["savedAt"] = %state.savedAt

  if j.hasKey("prog"):
    j["prog"]["cur"] = %state.prog.cur
    j["prog"]["max"] = %state.prog.maxStage

  if j.hasKey("chests"):
    j["chests"]["branco"] = %state.chests.branco
    j["chests"]["azul"] = %state.chests.azul
    j["chests"]["dourado"] = %state.chests.dourado
    j["chests"]["vermelho"] = %state.chests.vermelho

  if j.hasKey("dung") and j["dung"].hasKey("lv"):
    j["dung"]["lv"]["arma"] = %state.dung.armaLv
    j["dung"]["lv"]["mouse"] = %state.dung.mouseLv
    j["dung"]["lv"]["teclado"] = %state.dung.tecladoLv
    j["dung"]["lv"]["mousepad"] = %state.dung.mousepadLv
    j["dung"]["lv"]["habilidade"] = %state.dung.habilidadeLv
    j["dung"]["lv"]["idolo"] = %state.dung.idoloLv

  if j.hasKey("arena"):
    j["arena"]["rp"] = %state.arena.rp
    j["arena"]["left"] = %state.arena.ticketsLeft
    j["arena"]["w"] = %state.arena.wins
    j["arena"]["l"] = %state.arena.losses

  if j.hasKey("guild"):
    if j["guild"].hasKey("boss"):
      j["guild"]["boss"]["left"] = %state.guild.bossTicketsLeft
    if j["guild"].hasKey("war"):
      j["guild"]["war"]["left"] = %state.guild.warTicketsLeft
    j["guild"]["coins"] = %state.guild.coins

  if j.hasKey("daily"):
    j["daily"]["gift"] = %state.daily.giftClaimed

  if j.hasKey("stats"):
    j["stats"]["opened"] = %state.stats.chestsOpened
    j["stats"]["kills"] = %state.stats.kills

  return $j
