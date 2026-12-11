-- JewelBank: banco de joyas con /pack y /unpack.
--
--   /pack                 muestra el saldo y la ayuda
--   /pack bless 10        guarda 10 Bless
--   /pack bless           guarda todas las Bless
--   /pack all             guarda todas las joyas
--   /unpack bless 10      retira 10 Bless
--   /unpack bless         retira todas las Bless que entren
--   /unpack all           retira todas las joyas que entren
--
-- Los comandos se habilitan en Data/CommandManager.txt (indices 66 y 67).
--
-- El saldo es por CUENTA (lo comparten todos sus personajes) y esta en la tabla
-- JewelBank de la base MuOnline99b. La crea la migracion 17_jewel_bank de la API:
-- sin ella los comandos avisan que el banco no esta disponible.
-- Cada movimiento queda en el log de scripts.
--
-- Textos sin tildes ni enie: el cliente 99b no siempre las muestra bien.

JewelBank = {
	PackCode   = 66,
	UnpackCode = 67,

	-- El mismo ODBC que usa el DataServer (DataServer.ini). Sin usuario ni clave
	-- entra con la cuenta de Windows, igual que el DataServer.
	Odbc = "MuOnline99b",
	User = "",
	Pass = "",

	RetrySeconds = 60,  -- espera entre intentos de conexion si la base no responde

	-- Item = grupo * 32 + numero (Data/Item/Item.txt)
	Jewels = {
		{ Key = "bless",    Item = 461, Name = "Bless"    },  -- (14,13)
		{ Key = "soul",     Item = 462, Name = "Soul"     },  -- (14,14)
		{ Key = "life",     Item = 464, Name = "Life"     },  -- (14,16)
		{ Key = "chaos",    Item = 399, Name = "Chaos"    },  -- (12,15)
		{ Key = "creation", Item = 470, Name = "Creation" },  -- (14,22)
	},

	-- Ventanas que tienen que estar cerradas: trade, shop, baul, chaos,
	-- tienda personal, transfer y entrenador.
	BlockedInterfaces = { [1]=true, [3]=true, [6]=true, [7]=true, [8]=true, [11]=true, [13]=true },
}

local JEWEL_LEVEL = 0

local function Say(aIndex,text)
	NoticeSend(aIndex,1,text)
end

local function Log(aIndex,text)
	LogPrint(string.format("[JewelBank][%s][%s] %s",GetObjectAccount(aIndex),GetObjectName(aIndex),text))
end

-- ---------------------------------------------------------------------------
-- Base de datos
-- ---------------------------------------------------------------------------

local connected = false
local lastTry   = nil
local token     = 0

-- Solo se consulta con una conexion confirmada: hacerlo sin conexion puede
-- colgar el GameServer. Tampoco se usa SQLDisconnect ni SQLCheck (el primero
-- impide reconectar y el segundo no detecta una conexion fallida).
local function Connect()

	if connected then return true end

	if lastTry ~= nil and os.time() - lastTry < JewelBank.RetrySeconds then
		return false
	end

	lastTry = os.time()
	connected = (SQLConnect(JewelBank.Odbc,JewelBank.User,JewelBank.Pass) == 1)

	return connected

end

-- Ejecuta una consulta de una fila y devuelve sus columnas numericas, o nil.
-- La fila tiene que traer el Token, para no leer datos de una consulta vieja.
local function QueryRow(buildSql,columns)

	if not Connect() then return nil end

	token = token + 1

	SQLClose()

	local row = nil

	if SQLQuery(buildSql(token)) == 1 and SQLFetch() == 1 and SQLGetNumber("Token") == token then

		row = {}

		for _, column in ipairs(columns) do
			row[column] = SQLGetNumber(column)
		end

	end

	SQLClose()

	if row == nil then
		connected = false
		LogPrint("[JewelBank] ERROR: fallo la consulta a la base")
	end

	return row

end

local function Quote(text)
	return "'"..string.gsub(text,"'","''").."'"
end

-- Devuelve los saldos de la cuenta, o nil si la base no responde.
local function LoadBank(account)

	local columns, sums = {}, {}

	for _, jewel in ipairs(JewelBank.Jewels) do
		table.insert(columns,jewel.Key)
		table.insert(sums,string.format("ISNULL(SUM(CASE WHEN Jewel='%s' THEN Amount ELSE 0 END),0) AS [%s]",jewel.Key,jewel.Key))
	end

	return QueryRow(function(id)
		return "SELECT "..id.." AS Token, "..table.concat(sums,", ").." FROM dbo.JewelBank WHERE Account="..Quote(account)
	end,columns)

end

-- Suma o resta joyas. "before" es el saldo leido recien.
-- Devuelve "ok", "no" (no se aplico) o "unknown" (no se pudo confirmar).
local function MoveBank(account,jewel,delta,before)

	local row = QueryRow(function(id)
		return string.format("EXEC dbo.JewelBank_Move %s,'%s',%d,%d",Quote(account),jewel.Key,delta,id)
	end,{"Ok","Balance"})

	if row ~= nil then
		if row.Ok == 1 then return "ok" end
		return "no"
	end

	-- Se corto en el medio: reconectamos y miramos si llego a aplicarse.
	lastTry = nil

	local bank = LoadBank(account)

	if bank == nil then return "unknown" end
	if bank[jewel.Key] == before + delta then return "ok" end
	if bank[jewel.Key] == before then return "no" end

	return "unknown"

end

-- ---------------------------------------------------------------------------
-- Comandos
-- ---------------------------------------------------------------------------

local function FindJewel(key)

	for _, jewel in ipairs(JewelBank.Jewels) do
		if jewel.Key == key then return jewel end
	end

end

local function CountJewel(aIndex,jewel)
	return InventoryGetItemCount(aIndex,jewel.Item,JEWEL_LEVEL) or 0
end

local function GiveJewel(aIndex,jewel,count)

	for n=1,count,1 do
		ItemGiveEx(aIndex,jewel.Item,JEWEL_LEVEL,0,0,0,0,0,0)
	end

end

local function ShowHelp(aIndex)

	local bank = LoadBank(GetObjectAccount(aIndex))

	if bank == nil then
		Say(aIndex,"El banco no esta disponible, proba en un rato.")
		return
	end

	Say(aIndex,string.format("Banco: %d Bless, %d Soul, %d Life, %d Chaos, %d Creation",bank.bless,bank.soul,bank.life,bank.chaos,bank.creation))
	Say(aIndex,"Guardar: /pack bless 10   o   /pack all")
	Say(aIndex,"Retirar: /unpack bless 10   o   /unpack all")

end

local function PackJewel(aIndex,jewel,count)

	local account = GetObjectAccount(aIndex)
	local bank = LoadBank(account)

	if bank == nil then
		Say(aIndex,"El banco no esta disponible, proba en un rato.")
		return
	end

	local had = CountJewel(aIndex,jewel)

	InventoryDelItemCount(aIndex,jewel.Item,JEWEL_LEVEL,count)

	-- Acreditamos solo lo que realmente salio del inventario.
	local removed = had - CountJewel(aIndex,jewel)

	if removed <= 0 then
		Say(aIndex,"No se pudieron guardar las joyas.")
		return
	end

	local before = bank[jewel.Key]
	local result = MoveBank(account,jewel,removed,before)

	if result == "unknown" then
		-- Sin certeza no se devuelve nada (se podrian duplicar): queda en el log.
		Log(aIndex,string.format("REVISAR pack %d %s sin confirmar (saldo previo %d)",removed,jewel.Name,before))
		Say(aIndex,"Error del banco. Avisale a un admin, quedo registrado.")
		return
	end

	if result == "no" then
		GiveJewel(aIndex,jewel,removed)
		Log(aIndex,string.format("ERROR al guardar, se devuelven %d %s",removed,jewel.Name))
		Say(aIndex,"El banco no esta disponible, te devolvi las joyas.")
		return
	end

	bank[jewel.Key] = before + removed

	-- Guarda el personaje ya sin las joyas: si el server se cae, no se duplican.
	UserInfoSend(aIndex)

	Log(aIndex,string.format("pack %d %s (saldo %d)",removed,jewel.Name,bank[jewel.Key]))
	Say(aIndex,string.format("Guardaste %d %s. En el banco: %d.",removed,jewel.Name,bank[jewel.Key]))

end

-- "free" es el lugar libre en el inventario. Devuelve cuantas joyas entrego.
local function UnpackJewel(aIndex,jewel,count,free)

	local account = GetObjectAccount(aIndex)
	local bank = LoadBank(account)

	if bank == nil then
		Say(aIndex,"El banco no esta disponible, proba en un rato.")
		return 0
	end

	local balance = bank[jewel.Key]

	if balance <= 0 or (count ~= nil and count > balance) then
		Say(aIndex,string.format("Tenes %d %s en el banco.",balance,jewel.Name))
		return 0
	end

	count = count or math.min(balance,free)

	if free <= 0 or count > free then
		Say(aIndex,string.format("Te entran solo %d joyas en el inventario.",free))
		return 0
	end

	-- Primero se descuenta y recien despues se entrega.
	local result = MoveBank(account,jewel,-count,balance)

	if result == "unknown" then
		Log(aIndex,string.format("REVISAR unpack %d %s sin confirmar (saldo previo %d)",count,jewel.Name,balance))
		Say(aIndex,"Error del banco. Avisale a un admin, quedo registrado.")
		return 0
	end

	if result == "no" then
		Log(aIndex,string.format("ERROR al guardar, no se retiran %d %s",count,jewel.Name))
		Say(aIndex,"El banco no esta disponible, proba en un rato.")
		return 0
	end

	bank[jewel.Key] = balance - count

	Log(aIndex,string.format("unpack %d %s (saldo %d)",count,jewel.Name,bank[jewel.Key]))

	GiveJewel(aIndex,jewel,count)

	Say(aIndex,string.format("Retiraste %d %s. En el banco: %d.",count,jewel.Name,bank[jewel.Key]))

	return count

end

local function UnpackAll(aIndex)

	local bank = LoadBank(GetObjectAccount(aIndex))

	if bank == nil then
		Say(aIndex,"El banco no esta disponible, proba en un rato.")
		return
	end

	local free = InventoryGetFreeSlotCount(aIndex) or 0
	local found = false

	for _, jewel in ipairs(JewelBank.Jewels) do

		if bank[jewel.Key] > 0 then

			found = true

			if free <= 0 then
				Say(aIndex,"No entran mas joyas en el inventario.")
				return
			end

			local given = UnpackJewel(aIndex,jewel,nil,free)

			-- Las joyas llegan un instante despues: el lugar que van a ocupar
			-- se descuenta aca, no alcanza con volver a contarlo.
			free = free - given

			if given == 0 then return end

		end

	end

	if not found then Say(aIndex,"No tenes joyas en el banco.") end

end

function JewelBank_OnCommandManager(aIndex,code,arg)

	if code ~= JewelBank.PackCode and code ~= JewelBank.UnpackCode then
		return 0
	end

	local words = {}

	for word in string.gmatch(string.lower(arg or ""),"%S+") do
		table.insert(words,word)
	end

	local name, amount = words[1], words[2]

	if name == nil then
		ShowHelp(aIndex)
		return 1
	end

	if GetObjectConnected(aIndex) ~= OBJECT_ONLINE then
		return 1
	end

	if JewelBank.BlockedInterfaces[GetObjectInterface(aIndex)] then
		Say(aIndex,"Cerra las ventanas abiertas (trade, baul, chaos) y proba de nuevo.")
		return 1
	end

	if code == JewelBank.PackCode and (name == "all") then

		local found = false

		for _, jewel in ipairs(JewelBank.Jewels) do

			local have = CountJewel(aIndex,jewel)

			if have > 0 then
				found = true
				PackJewel(aIndex,jewel,have)
			end

		end

		if not found then Say(aIndex,"No tenes joyas en el inventario.") end

		return 1

	end

	if code == JewelBank.UnpackCode and name == "all" then
		UnpackAll(aIndex)
		return 1
	end

	local jewel = FindJewel(name)

	if jewel == nil then
		Say(aIndex,"Joyas: bless, soul, life, chaos, creation.")
		return 1
	end

	local count = nil -- nil = todas

	if amount ~= nil and amount ~= "all" then

		-- Solo digitos: nada de negativos ni decimales.
		count = string.match(amount,"^%d%d?%d?%d?%d?%d?$") and tonumber(amount)

		if not count or count <= 0 then
			Say(aIndex,"Cantidad invalida. Ejemplo: bless 10")
			return 1
		end

	end

	if code == JewelBank.UnpackCode then
		UnpackJewel(aIndex,jewel,count,InventoryGetFreeSlotCount(aIndex) or 0)
		return 1
	end

	local have = CountJewel(aIndex,jewel)

	if have <= 0 or (count ~= nil and count > have) then
		Say(aIndex,string.format("Tenes %d %s en el inventario.",have,jewel.Name))
		return 1
	end

	PackJewel(aIndex,jewel,count or have)

	return 1

end

BridgeFunctionAttach("OnCommandManager","JewelBank_OnCommandManager")
