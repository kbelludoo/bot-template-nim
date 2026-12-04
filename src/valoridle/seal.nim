# ⚡ Valor Idle Cryptographic Seal Engine (100% Bitwise Parity with valoridle.com.br)
# Algoritmo de assinatura de integridade para saves locais e em nuvem (Firestore)
import std/[strutils, base64]

{.push overflowChecks: off.}

proc toBase36*(val: uint32): string =
  const digits = "0123456789abcdefghijklmnopqrstuvwxyz"
  if val == 0: return "0"
  var v = val
  var res = ""
  while v > 0'u32:
    let rem = v mod 36'u32
    res.add(digits[rem.int])
    v = v div 36'u32
  result = newString(res.len)
  for idx, ch in res:
    result[res.len - 1 - idx] = ch

proc sealOf*(payload: string, uid: string = ""): string =
  ## Gera o selo criptográfico determinístico idêntico ao jogo client-side
  let n = "vI" & uid & " " & $payload.len & "Lq"
  var r: int32 = cast[int32](2654435761'u32) xor cast[int32](1540483477'u32)
  var o: int32 = cast[int32](2246822507'u32) xor (payload.len.int32 * 668265261'i32)
  var a: int32 = cast[int32](3266489909'u32)
  var i: int32 = 668265263'i32

  proc l(c: int32) =
    r = (r xor c) * 16777619'i32
    o = ((o xor c) * 1540483477'i32) xor cast[int32](cast[uint32](o) shr 15)
    a = ((a + c) * 739982445'i32) xor cast[int32](cast[uint32](r) shr 13)
    i = ((i xor (c + a)) * 695872825'i32) xor cast[int32](cast[uint32](i) shr 11)

  for idx in 0 ..< n.len:
    l(n[idx].ord.int32)
  for idx in 0 ..< payload.len:
    l(payload[idx].ord.int32)
  for idx in 0 ..< n.len:
    let charVal = n[n.len - 1 - idx].ord.int32 xor 90'i32
    l(charVal)

  proc s(x: int32): string =
    let ux = cast[uint32](x)
    let folded = ux xor (ux shr 16)
    return toBase36(folded)

  return s(r) & "." & s(o) & "." & s(a) & "." & s(i)

proc sealOk*(payload, seal: string, uid: string = ""): bool =
  ## Valida se o selo de integridade confere exatamente com o payload
  if seal.len == 0: return false
  return seal == sealOf(payload, uid)

proc exportSaveCode*(jsonPayload: string, uid: string = ""): string =
  ## Converte o JSON do estado para a string de exportação padrão VI2:<selo>:<base64>
  let seal = sealOf(jsonPayload, uid)
  let b64 = encode(jsonPayload)
  return "VI2:" & seal & ":" & b64

proc importSaveCode*(saveCode: string, uid: string = ""): string =
  ## Descompacta e valida uma string de exportação do jogo
  if not saveCode.startsWith("VI2:"):
    raise newException(ValueError, "Formato de save inválido: prefixo VI2 ausente")
  let parts = saveCode.split(":")
  if parts.len != 3:
    raise newException(ValueError, "Estrutura do código de save malformada")
  let expectedSeal = parts[1]
  let decodedJson = decode(parts[2])
  if not sealOk(decodedJson, expectedSeal, uid):
    raise newException(ValueError, "Falha de verificação de integridade do selo criptográfico (Selo inválido)")
  return decodedJson

{.pop.}
