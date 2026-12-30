## Teste da mini IA do bot-template-nim: empacotamento ternario,
## limite do ajuste e aprendizado mudando a saida.
import std/[os, strutils]
import std/unittest
import src/mini_ia

suite "mini IA bot-template-nim":
  test "empacotamento ternario 5 por byte sem erro":
    var pesos: seq[int]
    for i in 0 ..< 20: pesos.add((i mod 3) - 1)
    let bytes = empacotarTernario(pesos)
    check bytes.len == 4
    check desempacotarTernario(bytes, 20) == pesos

  test "sem dados devolve a base e extremo respeita o limite":
    let ia = novaMiniIaTemplate()
    check ia.timeoutHttpMs(MedidasTemplate()) == AjusteBase
    var m = MedidasTemplate()
    m.errosHttp = 1000.0
    let ajuste = ia.timeoutHttpMs(m)
    check ajuste >= AjusteMinimo and ajuste <= AjusteMaximo

  test "aprendizado muda a saida":
    var ia = novaMiniIaTemplate()
    var m = MedidasTemplate()
    m.errosHttp = 5.0
    let antes = ia.timeoutHttpMs(m)
    for _ in 1 .. 30:
      ia.registrarResultado(m, funcionou = false)
    let depois = ia.timeoutHttpMs(m)
    echo "  ajuste antes=", antes, " depois de aprender=", depois,
         " pesos=", ia.pesos, " empacotados=", ia.pesosEmpacotados().len, " byte(s)"
    check depois != antes

suite "log persistente mini IA bot-template-nim":
  test "aprender grava log legivel e nova instancia retoma":
    let caminho = getTempDir() / "mini_ia_log_teste_bot-template-nim.log"
    removeFile(caminho)
    var m = MedidasTemplate()
    m.latenciaHttpMs = 1000.0
    var ia = novaMiniIaTemplate(caminho)
    for _ in 1 .. 30:
      ia.registrarResultado(m, funcionou = false)
    check fileExists(caminho)
    let conteudo = readFile(caminho)
    check "ts=" in conteudo
    check "entradas=" in conteudo
    check "ajuste=" in conteudo
    check "resultado=ruim" in conteudo
    check "pesos=" in conteudo
    var ia2 = novaMiniIaTemplate(caminho)
    check ia2.pesos == ia.pesos
    check ia2.timeoutHttpMs(m) == ia.timeoutHttpMs(m)
    echo "  log: ", conteudo.splitLines()[^2]
    removeFile(caminho)

  test "log ausente ou corrompido nao quebra":
    let caminho = getTempDir() / "mini_ia_log_teste_bot-template-nim.log"
    removeFile(caminho)
    check novaMiniIaTemplate(caminho).pesos == novaMiniIaTemplate("").pesos
    writeFile(caminho, "lixo sem pesos\npesos=zz\npesos=\n")
    check novaMiniIaTemplate(caminho).pesos == novaMiniIaTemplate("").pesos
    removeFile(caminho)
