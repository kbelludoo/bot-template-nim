# ⚡ Valor Idle Native Browser Controller (Pure Nim 2.2+ Chrome Runner)
# Zero dependências externas (sem Node.js, sem Puppeteer, sem npm).
# Executa diretamente o binário Chromium/Chrome com perfil persistente e CDP.

import std/[os, osproc, httpclient, json, strutils, times]
import ../auth/cdp_ticket

type
  BrowserController* = ref object
    binPath*: string
    userDataDir*: string
    debugPort*: int
    targetUrl*: string
    process*: Process
    running*: bool

proc newBrowserController*(userDataDir = "chrome-profile", debugPort = 9222, targetUrl = "https://valoridle.com.br/"): BrowserController =
  result = BrowserController(
    binPath: findBrowserPath(),
    userDataDir: userDataDir,
    debugPort: debugPort,
    targetUrl: targetUrl,
    process: nil,
    running: false
  )

proc start*(bc: BrowserController): bool =
  if bc.running and not bc.process.isNil:
    return true

  createDir(bc.userDataDir)

  let args = [
    "--headless=new",
    "--no-sandbox",
    "--disable-setuid-sandbox",
    "--disable-dev-shm-usage",
    "--disable-gpu",
    "--no-first-run",
    "--no-zygote",
    "--user-data-dir=" & bc.userDataDir,
    "--remote-debugging-port=" & $bc.debugPort,
    "--remote-debugging-address=127.0.0.1",
    bc.targetUrl
  ]

  echo "🌐 [Nim Browser] Iniciando Chromium nativo: ", bc.binPath
  echo "📁 [Nim Browser] Perfil persistente (userDataDir): ", bc.userDataDir
  echo "🔌 [Nim Browser] Porta CDP: ", bc.debugPort

  try:
    bc.process = startProcess(
      bc.binPath,
      args = args,
      options = {poUsePath, poStderrToStdout}
    )
    bc.running = true
    echo "✅ [Nim Browser] Processo Chromium ativo (PID: ", bc.process.processID, ")"
    return true
  except CatchableError as e:
    echo "❌ [Nim Browser] Falha ao iniciar Chromium: ", e.msg
    bc.running = false
    return false

proc checkCdpHealth*(bc: BrowserController, timeoutMs = 5000): bool =
  ## Consulta o endpoint /json/version nativo do Chrome via HTTP puro em Nim
  let client = newHttpClient(timeout = timeoutMs)
  defer: client.close()
  try:
    let resp = client.getContent("http://127.0.0.1:" & $bc.debugPort & "/json/version")
    let data = parseJson(resp)
    return data.hasKey("Browser") or data.hasKey("webSocketDebuggerUrl")
  except CatchableError:
    return false

proc getTabs*(bc: BrowserController): JsonNode =
  ## Lista as abas ativas via /json/list nativo do CDP
  let client = newHttpClient(timeout = 3000)
  defer: client.close()
  try:
    let resp = client.getContent("http://127.0.0.1:" & $bc.debugPort & "/json/list")
    return parseJson(resp)
  except CatchableError:
    return newJArray()

proc stop*(bc: BrowserController) =
  if not bc.process.isNil:
    try:
      echo "🛑 [Nim Browser] Encerrando Chromium nativo (PID: ", bc.process.processID, ")..."
      bc.process.terminate()
      discard bc.process.waitForExit(3000)
      bc.process.close()
    except CatchableError:
      discard
    bc.process = nil
    bc.running = false
