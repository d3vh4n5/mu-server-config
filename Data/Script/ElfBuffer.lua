-- ElfBuffer: NPC elfa en Lorencia que da Greater Damage y Greater Defense
-- a los personajes nuevos cuando le hablan.
--
-- Cada NPC se spawnea en Data/Monster/Spawn/<mapa>.txt con la misma clase,
-- mapa y coordenadas que figuran en Npcs. Si se mueve uno, cambiar los dos.
--
-- Textos sin tildes ni enie: el cliente 99b no siempre las muestra bien.

ElfBuffer = {
	NpcClass = 236,          -- Golden Archer (modelo de elfa)

	-- Una por entrada de ciudad. Las demas Golden Archer siguen normales.
	Npcs = {
		{ Map = MAP_LORENCIA, X = 132, Y = 92  },  -- entrada norte
		{ Map = MAP_LORENCIA, X = 132, Y = 163 },  -- entrada sur
		{ Map = MAP_LORENCIA, X = 99,  Y = 126 },  -- entrada oeste
		{ Map = MAP_LORENCIA, X = 168, Y = 126 },  -- entrada este
		{ Map = MAP_DEVIAS,   X = 172, Y = 40  },  -- entrada oeste
		{ Map = MAP_DEVIAS,   X = 221, Y = 73  },  -- entrada sur
		{ Map = MAP_NORIA,    X = 168, Y = 85  },  -- entrada noroeste
		{ Map = MAP_NORIA,    X = 161, Y = 114 },  -- entrada oeste
		{ Map = MAP_NORIA,    X = 203, Y = 128 },  -- entrada sureste
		{ Map = MAP_ARENA,    X = 61,  Y = 136 },  -- Stadium, entrada norte
	},

	MaxLevel = 220,          -- nivel maximo para recibir el buff (0 = sin limite)
	MaxReset = 10,           -- resets maximos (0 = solo personajes sin reset)
	Price    = 0,            -- zen que cobra (0 = gratis)

	Duration = 1800,         -- segundos (1800 = 30 minutos)

	-- Formula del Elf Soldier: crece con el nivel del jugador.
	-- Danio   = DamageBase  + nivel / DamagePerLevel   (nivel 1: 45, nivel 220: 118)
	-- Defensa = DefenseBase + nivel / DefensePerLevel  (nivel 1: 50, nivel 220: 94)
	DamageBase      = 45,    -- Greater Damage: suma al danio fisico, magico y curse
	DamagePerLevel  = 3,
	DefenseBase     = 50,    -- Greater Defense: suma a la defensa
	DefensePerLevel = 5,
}

-- Indices de Data/Skill/EffectList.txt
local EFFECT_GREATER_DAMAGE  = 1
local EFFECT_GREATER_DEFENSE = 2

local function IsElfBufferNpc(npcIndex)

	if GetObjectClass(npcIndex) ~= ElfBuffer.NpcClass then
		return false
	end

	local map, x, y = GetObjectMap(npcIndex), GetObjectMapX(npcIndex), GetObjectMapY(npcIndex)

	for _, npc in ipairs(ElfBuffer.Npcs) do
		if npc.Map == map and npc.X == x and npc.Y == y then
			return true
		end
	end

	return false

end

function ElfBuffer_OnNpcTalk(aIndex,bIndex)

	-- No dependemos del orden de los parametros: el NPC es el de tipo OBJECT_NPC.
	local npcIndex, userIndex = aIndex, bIndex

	if GetObjectType(npcIndex) ~= OBJECT_NPC then
		npcIndex, userIndex = bIndex, aIndex
	end

	if GetObjectType(npcIndex) ~= OBJECT_NPC or GetObjectType(userIndex) ~= OBJECT_USER then
		return 0
	end

	if not IsElfBufferNpc(npcIndex) then
		return 0 -- otro NPC (incluido el Golden Archer original): comportamiento normal
	end

	if GetObjectReset(userIndex) > ElfBuffer.MaxReset
		or (ElfBuffer.MaxLevel > 0 and GetObjectLevel(userIndex) > ElfBuffer.MaxLevel) then
		ChatTargetSend(npcIndex,userIndex,"Ya sos fuerte, mi bendicion es para los nuevos.")
		return 1
	end

	if ElfBuffer.Price > 0 then

		local money = GetObjectMoney(userIndex)

		if money < ElfBuffer.Price then
			ChatTargetSend(npcIndex,userIndex,string.format("Necesitas %d zen para mi bendicion.",ElfBuffer.Price))
			return 1
		end

		SetObjectMoney(userIndex,money-ElfBuffer.Price)
		MoneySend(userIndex,money-ElfBuffer.Price)

	end

	-- EffectAdd(index, tipo, efecto, duracion, valor1, valor2, valor3, valor4)
	-- tipo 0 = la duracion se descuenta en segundos.
	local level   = GetObjectLevel(userIndex)
	local damage  = ElfBuffer.DamageBase  + math.floor(level / ElfBuffer.DamagePerLevel)
	local defense = ElfBuffer.DefenseBase + math.floor(level / ElfBuffer.DefensePerLevel)

	EffectAdd(userIndex,0,EFFECT_GREATER_DAMAGE,ElfBuffer.Duration,damage,0,0,0)
	EffectAdd(userIndex,0,EFFECT_GREATER_DEFENSE,ElfBuffer.Duration,defense,0,0,0)

	ChatTargetSend(npcIndex,userIndex,"Que la bendicion de las elfas te acompanie!")
	NoticeSend(userIndex,1,string.format("Recibiste la bendicion de la elfa por %d minutos.",ElfBuffer.Duration/60))

	return 1

end

BridgeFunctionAttach("OnNpcTalk","ElfBuffer_OnNpcTalk")
