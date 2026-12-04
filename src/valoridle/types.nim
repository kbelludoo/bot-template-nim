# ⚡ Valor Idle Typed Game State Schema (100% Fidelity with Engine State S)
import std/[tables, json]

type
  HeroRole* = enum
    hrTank = "tank"
    hrDps = "dps"
    hrHealer = "healer"
    hrBuffer = "buffer"

  HeroStats* = object
    atk*: int
    defVal*: int
    sup*: int
    asVal*: int
    ms*: int
    crit*: int

  Hero* = object
    id*: int
    agentIndex*: int
    agentName*: string
    role*: HeroRole
    rarity*: int
    level*: int
    xp*: int
    txp*: int
    baseStats*: seq[int]
    abilities*: seq[int]
    equipment*: Table[string, int] # slot -> itemId
    locked*: bool
    potentialScore*: int
    grade*: string

  ItemSlot* = enum
    isArma = "arma"
    isArmadura = "armadura"
    isCapacete = "capacete"
    isBota = "bota"
    isAnel = "anel"
    isAmuleto = "amuleto"

  Item* = object
    id*: int
    name*: string
    slot*: string
    rarity*: int
    tier*: int
    score*: float
    stats*: Table[string, float]

  ChestsRecord* = object
    branco*: int
    azul*: int
    dourado*: int
    vermelho*: int

  ProgressionState* = object
    cur*: int
    maxStage*: int
    world*: int
    phase*: int
    autoAdvance*: bool
    farmStage*: int

  DungeonState* = object
    armaLv*: int
    mouseLv*: int
    tecladoLv*: int
    mousepadLv*: int
    habilidadeLv*: int
    idoloLv*: int
    day*: string

  ArenaState* = object
    rp*: int
    ticketsLeft*: int
    wins*: int
    losses*: int
    day*: string

  GuildState* = object
    name*: string
    level*: int
    xp*: int
    coins*: int
    bossTicketsLeft*: int
    warTicketsLeft*: int
    lastDonationDay*: string

  DailyState* = object
    day*: string
    giftClaimed*: bool

  GameStatistics* = object
    kills*: int
    minis*: int
    bosses*: int
    chestsOpened*: int
    crits*: int
    reds*: int
    xpRate*: float
    goldRate*: float

  ValorIdleState* = object
    version*: int
    epoch*: string
    created*: int64
    lastSeen*: int64
    savedAt*: int64
    seq*: int
    gold*: int64
    diamonds*: int64
    fragments*: int64
    playTime*: float
    invCap*: int
    heroCap*: int
    heroes*: seq[Hero]
    party*: seq[int] # IDs dos 5 herois na equipe ativa
    items*: seq[Item]
    chests*: ChestsRecord
    prog*: ProgressionState
    dung*: DungeonState
    arena*: ArenaState
    guild*: GuildState
    daily*: DailyState
    stats*: GameStatistics
    rawJson*: JsonNode

const AGENT_NAMES*: array[5, string] = ["bastiao", "brisa", "faisca", "torque", "lotus"]
