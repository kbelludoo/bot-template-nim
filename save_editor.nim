# ⚡ Valor Idle Save Editor & Cryptographic Signer CLI
# Descompacta, edita, assina criptograficamente e empacota saves do Valor Idle com 100% de paridade.
import std/[os, json, parseopt, strutils, syncio]
import src/valoridle/seal

const VERSION = "1.0.0"

proc printHelp() =
  echo """
================================================================================
     ⚡ VALOR IDLE SAVE EDITOR & CRYPTOGRAPHIC SIGNER (CLI v1.0.0) ⚡          
================================================================================
Uso:
  save_editor <comando> [opcoes]

Comandos:
  unpack    Descompacta e valida uma string de save 'VI2:...', gerando JSON legivel.
            Exemplo: save_editor unpack --in:"VI2:..." --out:save.json

  pack      Lê um arquivo JSON editado, assina com 'sealOf' e gera o codigo 'VI2:...'.
            Exemplo: save_editor pack --in:save.json --uid:"user_id_opcional"

  modify    Altera valores diretamente no save (ouro, diamantes, baus, etc.) e assina.
            Exemplo: save_editor modify --in:save.json --gold:999999 --dia:50000 --chests:100

  snippet   Gera o codigo JavaScript para colar no console do navegador e injetar
            o save diretamente no localStorage do jogo com o selo valido.
            Exemplo: save_editor snippet --in:save.json

Opcoes:
  -h, --help        Exibe esta mensagem de ajuda.
  -v, --version     Exibe a versao da ferramenta.
  --in:<arquivo>    Arquivo ou string de entrada.
  --out:<arquivo>   Arquivo de saida (opcional, padrao: stdout).
  --uid:<id>        UID da conta Firebase (opcional, padrao: vazio para conta local).
  --gold:<qtd>      Novo valor de ouro.
  --dia:<qtd>       Novo valor de diamantes.
  --frag:<qtd>      Novo valor de fragmentos.
  --chests:<qtd>    Quantidade de baus de cada cor (branco, azul, dourado, vermelho).
  --stage:<fase>    Fase atual e maxima (prog.cur e prog.max).
================================================================================
"""

proc stripBom*(s: string): string =
  if s.len >= 3 and s[0] == '\xEF' and s[1] == '\xBB' and s[2] == '\xBF':
    return s[3..^1]
  return s

proc handleUnpack(inputStr, outPath, uid: string) =
  var code = inputStr
  if fileExists(inputStr):
    code = stripBom(readFile(inputStr)).strip()
  elif code.len == 0:
    stderr.writeLine("❌ Erro: Forneça a string VI2:... ou caminho do arquivo via --in.")
    quit(2)

  try:
    let decodedJson = importSaveCode(code, uid)
    let parsed = parseJson(decodedJson)
    let formatted = pretty(parsed, 2)
    if outPath.len > 0:
      writeFile(outPath, formatted)
      echo "✅ Save descompactado com sucesso e selo validado! Salvo em: ", outPath
    else:
      echo formatted
  except CatchableError as e:
    stderr.writeLine("❌ Falha ao descompactar save: " & e.msg)
    quit(1)

proc handlePack(inputPath, outPath, uid: string) =
  if not fileExists(inputPath):
    stderr.writeLine("❌ Erro: Arquivo de entrada JSON não encontrado: " & inputPath)
    quit(2)

  try:
    let rawJson = stripBom(readFile(inputPath)).strip()
    # Minifica JSON para compatibilidade exata com o client do jogo
    let minified = $parseJson(rawJson)
    let saveCode = exportSaveCode(minified, uid)
    if outPath.len > 0:
      writeFile(outPath, saveCode)
      echo "✅ Save assinado e empacotado com sucesso! Salvo em: ", outPath
    else:
      echo saveCode
  except CatchableError as e:
    stderr.writeLine("❌ Falha ao empacotar e assinar save: " & e.msg)
    quit(1)

proc handleModify(inputPath, outPath, uid: string, gold, dia, frag, chests, stage: int64) =
  if not fileExists(inputPath):
    stderr.writeLine("❌ Erro: Arquivo JSON de save não encontrado: " & inputPath)
    quit(2)

  try:
    var j = parseJson(stripBom(readFile(inputPath)).strip())
    if gold >= 0: j["gold"] = %gold
    if dia >= 0: j["dia"] = %dia
    if frag >= 0: j["frag"] = %frag

    if chests >= 0:
      if not j.hasKey("chests"): j["chests"] = newJObject()
      j["chests"]["branco"] = %chests
      j["chests"]["azul"] = %chests
      j["chests"]["dourado"] = %chests
      j["chests"]["vermelho"] = %chests

    if stage >= 0:
      if not j.hasKey("prog"): j["prog"] = newJObject()
      j["prog"]["cur"] = %stage
      j["prog"]["max"] = %max(stage, j["prog"]{"max"}.getBiggestInt(stage))

    let minified = $j
    let saveCode = exportSaveCode(minified, uid)

    let finalOut = if outPath.len > 0: outPath else: inputPath
    writeFile(finalOut, pretty(j, 2))
    echo "✅ Save modificado com sucesso!"
    echo "   Ouro: ", j{"gold"}.getBiggestInt()
    echo "   Diamantes: ", j{"dia"}.getBiggestInt()
    echo "   Código de Importação VI2 assinado:"
    echo "--------------------------------------------------------------------------------"
    echo saveCode
    echo "--------------------------------------------------------------------------------"
  except CatchableError as e:
    stderr.writeLine("❌ Erro ao modificar save: " & e.msg)
    quit(1)

proc handleSnippet(inputPath, uid: string) =
  if not fileExists(inputPath):
    stderr.writeLine("❌ Erro: Arquivo JSON de save não encontrado: " & inputPath)
    quit(2)

  let minified = $parseJson(stripBom(readFile(inputPath)).strip())
  let seal = sealOf(minified, uid)
  let escapedJson = minified.replace("\\", "\\\\").replace("'", "\\'")

  echo "// ============================================================================"
  echo "// COLE ESTE SNIPPET NO CONSOLE (F12) EM https://valoridle.com.br/ E RECARREGUE"
  echo "// ============================================================================"
  echo "(() => {"
  echo "  const key = typeof acctKey === 'function' ? acctKey() : 'valor-idle-save-v1';"
  echo "  const saveJson = '" & escapedJson & "';"
  echo "  const seal = '" & seal & "';"
  echo "  localStorage.setItem(key, saveJson);"
  echo "  localStorage.setItem(key + ':sg', seal);"
  echo "  console.log('✅ Save e Selo Criptográfico injetados com sucesso! Recarregando...');"
  echo "  location.reload();"
  echo "})();"

proc main() =
  var cmd = ""
  var inputPath = ""
  var outPath = ""
  var uid = ""
  var gold: int64 = -1
  var dia: int64 = -1
  var frag: int64 = -1
  var chests: int64 = -1
  var stage: int64 = -1

  var p = initOptParser()
  while true:
    p.next()
    case p.kind
    of cmdEnd: break
    of cmdArgument:
      if cmd.len == 0:
        cmd = p.key
      else:
        if inputPath.len == 0: inputPath = p.key
    of cmdLongOption, cmdShortOption:
      case p.key.toLowerAscii
      of "h", "help":
        printHelp()
        quit(0)
      of "v", "version":
        echo "save_editor v", VERSION
        quit(0)
      of "in": inputPath = p.val
      of "out": outPath = p.val
      of "uid": uid = p.val
      of "gold": gold = parseBiggestInt(p.val)
      of "dia": dia = parseBiggestInt(p.val)
      of "frag": frag = parseBiggestInt(p.val)
      of "chests": chests = parseBiggestInt(p.val)
      of "stage": stage = parseBiggestInt(p.val)
      else:
        stderr.writeLine("Opção desconhecida: --" & p.key)
        quit(2)

  case cmd.toLowerAscii
  of "unpack": handleUnpack(inputPath, outPath, uid)
  of "pack": handlePack(inputPath, outPath, uid)
  of "modify": handleModify(inputPath, outPath, uid, gold, dia, frag, chests, stage)
  of "snippet": handleSnippet(inputPath, uid)
  of "":
    printHelp()
    quit(0)
  else:
    stderr.writeLine("Comando inválido: " & cmd)
    quit(2)

when isMainModule:
  main()
