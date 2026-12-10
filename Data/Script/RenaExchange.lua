-- RenaExchange: el Golden Archer canjea Rena por zen.
--
-- El Golden Archer original del GameServer solo suma las Rena a un contador
-- (tabla EventGoldenArcher) y nunca entrega premio. Este script reemplaza esa
-- ventana: al hablarle, saca las Rena del inventario y paga zen por cada una.
--
-- Solo atiende a los Golden Archer de la lista Npcs (las elfas de ElfBuffer
-- usan la misma clase 236 pero otras coordenadas y las atiende ElfBuffer.lua).
--
-- Textos sin tildes ni enie: el cliente 99b no siempre las muestra bien.

RenaExchange = {
	NpcClass = 236,          -- Golden Archer

	Npcs = {
		{ Map = MAP_LORENCIA, X = 175, Y = 120 },
		{ Map = MAP_DEVIAS,   X = 226, Y = 66  },
		{ Map = MAP_NORIA,    X = 189, Y = 126 },
	},

	RenaItem  = 469,         -- Rena (14,21): 14 * 32 + 21
	RenaLevel = 0,

	ZenPerRena = 1000000000, -- zen que paga por cada Rena (1kkk)
	MaxMoney   = 2000000000, -- tope de zen en el inventario del cliente
}

local function IsGoldenArcherNpc(npcIndex)

	if GetObjectClass(npcIndex) ~= RenaExchange.NpcClass then
		return false
	end

	local map, x, y = GetObjectMap(npcIndex), GetObjectMapX(npcIndex), GetObjectMapY(npcIndex)

	for _, npc in ipairs(RenaExchange.Npcs) do
		if npc.Map == map and npc.X == x and npc.Y == y then
			return true
		end
	end

	return false

end

function RenaExchange_OnNpcTalk(aIndex,bIndex)

	-- No dependemos del orden de los parametros: el NPC es el de tipo OBJECT_NPC.
	local npcIndex, userIndex = aIndex, bIndex

	if GetObjectType(npcIndex) ~= OBJECT_NPC then
		npcIndex, userIndex = bIndex, aIndex
	end

	if GetObjectType(npcIndex) ~= OBJECT_NPC or GetObjectType(userIndex) ~= OBJECT_USER then
		return 0
	end

	if not IsGoldenArcherNpc(npcIndex) then
		return 0
	end

	local renas = InventoryGetItemCount(userIndex,RenaExchange.RenaItem,RenaExchange.RenaLevel)

	if renas <= 0 then
		ChatTargetSend(npcIndex,userIndex,"Traeme Rena y te las cambio por zen.")
		NoticeSend(userIndex,1,string.format("Cada Rena vale %d zen.",RenaExchange.ZenPerRena))
		return 1
	end

	-- Solo canjeamos las que entran sin pasar el tope de zen.
	local money = GetObjectMoney(userIndex)
	local fit   = math.floor((RenaExchange.MaxMoney - money) / RenaExchange.ZenPerRena)
	local count = math.min(renas,fit)

	if count <= 0 then
		ChatTargetSend(npcIndex,userIndex,"Tenes demasiado zen encima, guarda un poco y volve.")
		return 1
	end

	InventoryDelItemCount(userIndex,RenaExchange.RenaItem,RenaExchange.RenaLevel,count)

	-- Pagamos solo lo que realmente se borro del inventario.
	local left = InventoryGetItemCount(userIndex,RenaExchange.RenaItem,RenaExchange.RenaLevel)
	count = renas - left

	if count <= 0 then
		ChatTargetSend(npcIndex,userIndex,"No pude tomar tus Rena, intenta de nuevo.")
		return 1
	end

	local total = count * RenaExchange.ZenPerRena

	SetObjectMoney(userIndex,money+total)
	MoneySend(userIndex,money+total)

	ChatTargetSend(npcIndex,userIndex,"Gracias por las Rena!")
	NoticeSend(userIndex,1,string.format("Canjeaste %d Rena por %d zen.",count,total))

	if left > 0 then
		NoticeSend(userIndex,1,string.format("Te quedan %d Rena: no entran mas por el tope de zen.",left))
	end

	return 1

end

BridgeFunctionAttach("OnNpcTalk","RenaExchange_OnNpcTalk")
