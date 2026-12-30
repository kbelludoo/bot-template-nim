import std/[httpclient, asyncdispatch, times]
import ../engine/stealth
import ../mini_ia

# Molde da ligacao mini IA <-> loop (os bots herdam este padrao):
# 1. instancia persistente no dono do loop (nunca nova a cada ciclo,
#    senao o aprendizado morre no ciclo e o log nunca grava);
# 2. medidas reais do programa antes do ajuste (nada de vetor zerado);
# 3. ajuste com limite aplicado no ciclo;
# 4. registrarResultado com o MESMO vetor quando o resultado real
#    do ciclo e conhecido (bom = deu certo, ruim = falhou);
# 5. sem dados o ajuste e a base de sempre; falha de log nunca
#    derruba o programa (gravarLog ja engole IOError/OSError).

type
  ResilientClient* = ref object
    client*: AsyncHttpClient
    stealth*: StealthEngine
    proxyUrl*: string
    ia*: MiniIaTemplate        ## especialista persistente deste cliente
    errosRecentes*: float      ## erros HTTP recentes (com decaimento)
    respostasOkRecentes*: float
    ultimaLatenciaMs*: float
    emVoo*: int                ## requisicoes aguardando resposta

proc medidasAtuais*(c: ResilientClient): MedidasTemplate =
  MedidasTemplate(
    errosHttp: c.errosRecentes,
    latenciaHttpMs: c.ultimaLatenciaMs,
    respostasOk: c.respostasOkRecentes,
    filaRequisicoes: c.emVoo.float)

proc concluirRequisicao*(c: ResilientClient, m: MedidasTemplate,
                         funcionou: bool, latenciaMs: float) =
  ## Fecha o ciclo: aprende com o resultado real da requisicao que
  ## rodou com o timeout ajustado e atualiza as medidas recentes.
  c.ia.registrarResultado(m, funcionou)
  c.errosRecentes *= 0.8
  c.respostasOkRecentes *= 0.8
  if funcionou: c.respostasOkRecentes += 1.0
  else: c.errosRecentes += 1.0
  c.ultimaLatenciaMs = latenciaMs

proc newResilientClient*(proxyUrl: string = "",
                         caminhoLog = "mini_ia.log"): ResilientClient =
  let proxyObj = if proxyUrl.len > 0: newProxy(proxyUrl) else: nil
  result = ResilientClient(
    client: newAsyncHttpClient(proxy = proxyObj),
    stealth: newStealthEngine(),
    proxyUrl: proxyUrl,
    ia: novaMiniIaTemplate(caminhoLog)
  )
  # Mini IA do molde ajusta o timeout HTTP (sem dados: 10s, como antes).
  result.client.timeout = result.ia.timeoutHttpMs(result.medidasAtuais())
  result.stealth.applyBrowserHeaders(result.client)

proc get*(c: ResilientClient, url: string): Future[string] {.async.} =
  await c.stealth.pacingStep()
  let m = c.medidasAtuais()
  c.client.timeout = c.ia.timeoutHttpMs(m)
  c.emVoo.inc()
  let t0 = epochTime()
  try:
    result = await c.client.getContent(url)
    c.concluirRequisicao(m, true, (epochTime() - t0) * 1000.0)
  except CatchableError:
    c.concluirRequisicao(m, false, (epochTime() - t0) * 1000.0)
    raise
  finally:
    c.emVoo.dec()

proc post*(c: ResilientClient, url, body: string): Future[string] {.async.} =
  await c.stealth.pacingStep()
  let m = c.medidasAtuais()
  c.client.timeout = c.ia.timeoutHttpMs(m)
  c.emVoo.inc()
  let t0 = epochTime()
  try:
    let resp = await c.client.post(url, body)
    result = await resp.body
    # Status nao-2xx e resultado ruim do ciclo, mas o corpo continua
    # sendo devolvido como antes (comportamento preservado).
    c.concluirRequisicao(m, int(resp.code) div 100 == 2,
                         (epochTime() - t0) * 1000.0)
  except CatchableError:
    c.concluirRequisicao(m, false, (epochTime() - t0) * 1000.0)
    raise
  finally:
    c.emVoo.dec()
