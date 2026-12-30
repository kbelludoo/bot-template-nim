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
    let ia = novaMiniIaTemplate("")
    check ia.timeoutHttpMs(MedidasTemplate()) == AjusteBase
    var m = MedidasTemplate()
    m.errosHttp = 1000.0
    let ajuste = ia.timeoutHttpMs(m)
    check ajuste >= AjusteMinimo and ajuste <= AjusteMaximo

  test "aprendizado muda a saida":
    var ia = novaMiniIaTemplate("")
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

import src/network/client

suite "aprendizado no loop bot-template-nim (molde)":
  test "ciclos HTTP reais gravam log, retomam e mudam o timeout":
    let caminho = getTempDir() / "mini_ia_loop_teste_bot-template-nim.log"
    removeFile(caminho)
    let c = newResilientClient(caminhoLog = caminho)
    # Sem dados: timeout padrao preservado.
    check c.client.timeout == AjusteBase
    check c.ia.timeoutHttpMs(c.medidasAtuais()) == AjusteBase
    # Ciclos como get/post fecham: medidas reais -> resultado real.
    # Requisicoes falhando com latencia alta devem empurrar o timeout.
    var timeoutAntes = 0
    for i in 1 .. 30:
      let m = c.medidasAtuais()
      if i == 2: timeoutAntes = c.ia.timeoutHttpMs(m)
      c.concluirRequisicao(m, funcionou = false, latenciaMs = 2500.0)
    let timeoutDepois = c.ia.timeoutHttpMs(c.medidasAtuais())
    check fileExists(caminho)
    let conteudo = readFile(caminho)
    check conteudo.count("resultado=ruim") == 30
    check "entradas=0.000,0.000,0.000,0.000" in conteudo  # 1o ciclo
    echo "  loop: timeout ciclo2=", timeoutAntes, " apos 30 erros=",
         timeoutDepois, " errosRecentes=", c.errosRecentes,
         " pesos=", c.ia.pesos
    check timeoutDepois != timeoutAntes
    check timeoutDepois >= AjusteMinimo and timeoutDepois <= AjusteMaximo
    # Reinicio: novo cliente relendo o mesmo log retoma os pesos.
    let c2 = newResilientClient(caminhoLog = caminho)
    check c2.ia.pesos == c.ia.pesos
    removeFile(caminho)

  test "ciclo bom tambem grava e log ilegivel nao derruba":
    let caminho = getTempDir() / "mini_ia_loop_teste_bot-template-nim.log"
    removeFile(caminho)
    let c = newResilientClient(caminhoLog = caminho)
    c.concluirRequisicao(c.medidasAtuais(), true, 120.0)
    check "resultado=bom" in readFile(caminho)
    removeFile(caminho)
    # Caminho impossivel: registrar nao pode levantar excecao.
    let cSemLog = newResilientClient(
      caminhoLog = getTempDir() / "pasta_que_nao_existe_xyz" / "mini_ia.log")
    cSemLog.concluirRequisicao(cSemLog.medidasAtuais(), false, 900.0)
    check cSemLog.errosRecentes > 0.0
