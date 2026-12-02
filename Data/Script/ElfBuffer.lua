-- ElfBuffer: NPC elfa en Lorencia que da Greater Damage y Greater Defense
-- a los personajes nuevos cuando le hablan.
--
-- El NPC se spawnea en Data/Monster/Spawn/000 - Lorencia.txt con la misma
-- clase, mapa y coordenadas que figuran aca. Si se mueve, cambiar los dos.
--
-- Textos sin tildes ni enie: el cliente 99b no siempre las muestra bien.

ElfBuffer = {
	NpcClass = 236,          -- Golden Archer (modelo de elfa ya cargado en Lorencia)
	NpcMap   = MAP_LORENCIA,
	NpcX     = 168,
	NpcY     = 126,

	MaxLevel = 220,          -- nivel maximo para recibir el buff (0 = sin limite)
	MaxReset = 10,           -- resets maximos (0 = solo personajes sin reset)
	Price    = 0,            -- zen que cobra (0 = gratis)

	Duration = 1800,         -- segundos (1800 = 30 minutos)
	Damage   = 40,           -- Greater Damage: suma al danio fisico, magico y curse
	Defense  = 30,           -- Greater Defense: suma a la defensa
}

-- Indices de Data/Skill/EffectList.txt
local EFFECT_GREATER_DAMAGE  = 1
local EFFECT_GREATER_DEFENSE = 2

local function IsElfBufferNpc(npcIndex)

	return GetObjectClass(npcIndex) == ElfBuffer.NpcClass
		and GetObjectMap(npcIndex) == ElfBuffer.NpcMap
		and GetObjectMapX(npcIndex) == ElfBuffer.NpcX
		and GetObjectMapY(npcIndex) == ElfBuffer.NpcY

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
	EffectAdd(userIndex,0,EFFECT_GREATER_DAMAGE,ElfBuffer.Duration,ElfBuffer.Damage,0,0,0)
	EffectAdd(userIndex,0,EFFECT_GREATER_DEFENSE,ElfBuffer.Duration,ElfBuffer.Defense,0,0,0)

	ChatTargetSend(npcIndex,userIndex,"Que la bendicion de las elfas te acompanie!")
	NoticeSend(userIndex,1,string.format("Recibiste la bendicion de la elfa por %d minutos.",ElfBuffer.Duration/60))

	return 1

end

BridgeFunctionAttach("OnNpcTalk","ElfBuffer_OnNpcTalk")
