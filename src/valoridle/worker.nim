# ⚡ Valor Idle Autonomous Worker (VPS 24/7 Automation Loop)
import std/[os, asyncdispatch, times, random, json, strutils]
import ../../config, ../../telemetry, ../../circuit_breaker, ../../pacing
import types, engine, seal

proc runValorIdleAccountLoop*(acc: AccountConfig, tAcc: AccountTelemetry, cb: CircuitBreaker) {.async.} =
  echo "🚀 [ValorIdle Bot] Iniciando automação 24/7 para: ", acc.name, " (", acc.id, ")"
  tAcc.addLog("Iniciando motor autônomo Valor Idle na VPS.")
  tAcc.running = true

  # 1. Carregamento do Save Real Oficial (VI2) se disponível
  var jsonPayload = ""
  for candidate in ["vps/save_code.txt", "save_code.txt"]:
    if fileExists(candidate):
      try:
        let rawCode = readFile(candidate).strip()
        if rawCode.startsWith("VI2:"):
          jsonPayload = importSaveCode(rawCode, acc.id)
          echo "✅ [ValorIdle Bot] Save oficial VI2 carregado com sucesso de: ", candidate
          tAcc.addLog("Save oficial importado: " & acc.name & " (" & acc.id & ")")
          break
      except CatchableError as e:
        echo "⚠️ [ValorIdle Bot] Aviso ao importar ", candidate, ": ", e.msg

  var vState: ValorIdleState
  if jsonPayload.len > 0:
    vState = parseValorIdleState(jsonPayload)
    echo "📊 [ValorIdle Bot] Sincronizado: Ouro=", vState.gold, ", Heróis=", vState.heroes.len, ", Baús=[B:", vState.chests.branco, ", A:", vState.chests.azul, ", V:", vState.chests.vermelho, "]"
  else:
    # Estado padrão inicial caso não haja save configurado
    var rawState = %*{
      "v": 1,
      "ep": "beta2",
      "created": epochTime().int64 * 1000,
      "lastSeen": epochTime().int64 * 1000,
      "savedAt": epochTime().int64 * 1000,
      "seq": 10,
      "gold": 5000,
      "dia": 150,
      "frag": 50,
      "play": 120.0,
      "invCap": 200,
      "heroCap": 200,
      "heroes": [
        {"id": 1, "a": 0, "r": 2, "lv": 12, "xp": 450, "txp": 1200, "b": [45, 60, 30, 20, 15, 10], "lk": true, "eq": {}},
        {"id": 2, "a": 1, "r": 2, "lv": 12, "xp": 420, "txp": 1150, "b": [30, 25, 70, 35, 20, 15], "lk": true, "eq": {}},
        {"id": 3, "a": 2, "r": 1, "lv": 10, "xp": 200, "txp": 800, "b": [75, 20, 15, 40, 25, 30], "lk": false, "eq": {}}
      ],
      "party": [1, 2, 3],
      "items": [
        {"id": 101, "name": "Espada de Ferro T2", "slot": "arma", "r": 2, "tier": 2, "stats": {"atk": 45.0, "crit": 5.0}},
        {"id": 102, "name": "Armadura de Couro T1", "slot": "armadura", "r": 1, "tier": 1, "stats": {"def": 25.0}},
        {"id": 103, "name": "Lixo de Sucata", "slot": "arma", "r": 0, "tier": 1, "stats": {"atk": 5.0}}
      ],
      "chests": {"branco": 8, "azul": 3, "dourado": 1, "vermelho": 0},
      "prog": {"cur": 15, "max": 20, "auto": true, "farm": 12},
      "dung": {"day": "", "lv": {"arma": 2, "mouse": 1, "teclado": 1, "mousepad": 1, "habilidade": 1, "idolo": 1}},
      "arena": {"rp": 1200, "left": 5, "w": 10, "l": 2, "day": ""},
      "guild": {"name": "Clutch VPS", "lv": 3, "xp": 500, "coins": 450, "boss": {"left": 3}, "war": {"left": 3}, "don": {"day": ""}},
      "daily": {"day": "", "gift": false},
      "stats": {"kills": 350, "minis": 12, "bosses": 3, "opened": 25, "crits": 120, "reds": 2, "xpRate": 500.0, "goldRate": 250.0}
    }
    vState = parseValorIdleState($rawState)

  var cycleCount = 0
  while true:
    tAcc.lastHeartbeat = epochTime()

    if not cb.canExecute():
      tAcc.status = "circuit_open"
      await sleepAsync(5000)
      continue

    try:
      cycleCount.inc()
      tAcc.status = "hunting"

      # Pacing humanizado orgânico (3 a 5 segundos por ciclo na VPS)
      await paceAction(3500)

      # 1. Simulação de Combate & Progressão
      vState.stats.kills.inc(rand(2..5))
      vState.gold += rand(75..150)
      let gainedXp = rand(200..450)
      for idx in 0 ..< vState.heroes.len:
        vState.heroes[idx].xp += gainedXp
        if vState.heroes[idx].xp >= 1000:
          vState.heroes[idx].xp -= 1000
          vState.heroes[idx].level.inc()
          tAcc.addLog("Herói " & vState.heroes[idx].agentName & " evoluiu para Nv." & $vState.heroes[idx].level)

      # 2. Auto-Chests (se habilitado)
      if acc.settings.autoChests and cycleCount mod 4 == 0:
        let opened = autoOpenChests(vState, 5)
        if opened > 0:
          tAcc.addLog("Baús abertos: " & $opened & " baús. Ouro atual: " & $vState.gold)

      # 3. Auto-Equip Melhores Itens e Auto-Sell Junk
      if acc.settings.autoSell and cycleCount mod 6 == 0:
        let equips = autoEquipBestGear(vState)
        for eq in equips:
          tAcc.addLog(eq)
        let sold = autoSellJunk(vState, minRarityToKeep = 1)
        if sold > 0:
          tAcc.addLog("Limpeza de inventário: " & $sold & " itens vendidos.")

      # 4. Auto-Dungeons, Arena e Guilda
      if cycleCount mod 10 == 0:
        if vState.arena.ticketsLeft > 0:
          let battles = autoArenaBattles(vState)
          tAcc.addLog("Arena PvP: " & $battles & " vitórias registradas! RP: " & $vState.arena.rp)

        let gTasks = autoGuildTasks(vState)
        for gt in gTasks:
          tAcc.addLog(gt)

      # 5. Diárias
      if acc.settings.autoDaily and cycleCount mod 20 == 0:
        if autoClaimDailies(vState):
          tAcc.addLog("Recompensa diária coletada com sucesso (+10.000 ouro, +100 gemas)!")

      # Atualiza telemetria da conta
      tAcc.kills = vState.stats.kills
      tAcc.gold = vState.gold.int
      tAcc.level = if vState.heroes.len > 0: vState.heroes[0].level else: 1
      tAcc.exp = if vState.heroes.len > 0: vState.heroes[0].xp else: 0

      # Validação periódica do selo criptográfico
      vState.savedAt = epochTime().int64 * 1000
      let updatedJson = syncBackToJson(vState)
      let currentSeal = sealOf(updatedJson, acc.credentials.email)
      tAcc.currentSeal = currentSeal

      cb.recordSuccess()
    except CatchableError as e:
      echo "⚠️ [ValorIdle Bot] Erro na conta ", acc.id, ": ", e.msg
      tAcc.addLog("Erro na automação: " & e.msg)
      cb.recordFailure()
      await sleepAsync(3000)
