--[[
    Raid Roll - Comunidad Aura
    Autor original: Musou (Killerpet)
    Adaptado y modificado por Ozmage para WowAura
    Fecha: 08/12/2026

    Este archivo agrega:
      * El logo de Comunidad Aura (grande y transparente) en las ventanas.
      * El "Registro de botín": guarda los avisos del servidor del tipo
          "IMPORTANTE: Fulano ha recibido el item: [Objeto] con referencia: 123 , YA TIENE OTRO ITEM IGUAL..."
          "Fulano ha recibido el item: [Objeto] con referencia: 123"
      * Los apartados "Registro de botín", "Cuenta atrás" y "Acerca de" en las opciones.
      * La cuenta atrás grande en pantalla (10, 9, 8...) y el ganador.
      * Ventanas que se pueden estirar y columnas ajustables en el registro.
      * "Guardar en archivo": el registro queda en los datos guardados y
        Exportar_registro.bat lo saca a un .txt / .csv en el Escritorio.
]]

RR_AURA_VERSION = "1.2 (08/12/2026)"
RR_AURA_CREDITO = "Adaptado y modificado por Ozmage para WowAura"
RR_AURA_LOGO = "Interface\\AddOns\\RaidRoll\\Images\\AuraLogo"

local LOGO_RATIO = 615 / 297   -- proporción del logo original
local MAX_REGISTROS = 5000      -- cuando se supera, se borran los más viejos
local ALTO_FILA = 18

local AuraListo = false

----------------------------------------------------------------------
-- Utilidades
----------------------------------------------------------------------

local function Imprimir(texto)
	if DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cFF69CCF0[Raid Roll Aura]|r " .. texto)
	end
end

local function DB()
	if type(RaidRoll_AuraLog) ~= "table" then RaidRoll_AuraLog = {} end
	local db = RaidRoll_AuraLog
	if type(db.registros) ~= "table" then db.registros = {} end
	if type(db.refs) ~= "table" then db.refs = {} end
	if db.activo == nil then db.activo = true end
	if db.soloGrupo == nil then db.soloGrupo = false end
	if db.avisoChat == nil then db.avisoChat = false end
	if db.sonidoDup == nil then db.sonidoDup = false end
	if db.cuentaPantalla == nil then db.cuentaPantalla = true end
	if db.anunciarRef == nil then db.anunciarRef = true end
	if db.avisoBanda == nil then db.avisoBanda = true end
	if db.cuentaEscala == nil then db.cuentaEscala = 1 end
	if type(db.columnas) ~= "table" then db.columnas = {} end
	return db
end

local function Recortar(s)
	if not s then return "" end
	return (string.gsub(s, "^%s*(.-)%s*$", "%1"))
end

-- Quita colores y enlaces, deja el texto tal como se lee en el chat
local function TextoPlano(s)
	s = string.gsub(s, "|c%x%x%x%x%x%x%x%x", "")
	s = string.gsub(s, "|r", "")
	s = string.gsub(s, "|H[^|]*|h", "")
	s = string.gsub(s, "|h", "")
	return s
end

----------------------------------------------------------------------
-- Logo de Aura (marca de agua grande y transparente)
----------------------------------------------------------------------

function RR_Aura_AddLogo(frame, alpha, margen)
	if not frame then return end
	if frame.rrAuraLogo then return frame.rrAuraLogo end

	local tex = frame:CreateTexture(nil, "BORDER")
	tex:SetTexture(RR_AURA_LOGO)
	tex:SetAlpha(alpha or 0.25)
	tex:SetPoint("CENTER", frame, "CENTER", 0, 0)
	frame.rrAuraLogo = tex
	margen = margen or 20

	local function Ajustar()
		local w = (frame:GetWidth() or 0) - margen
		local h = (frame:GetHeight() or 0) - margen
		if w <= 0 or h <= 0 then return end
		local ancho = math.min(w, h * LOGO_RATIO)
		tex:SetWidth(ancho)
		tex:SetHeight(ancho / LOGO_RATIO)
	end

	Ajustar()
	frame:HookScript("OnSizeChanged", Ajustar)
	frame:HookScript("OnShow", Ajustar)
	return tex
end

----------------------------------------------------------------------
-- Captura de los avisos del servidor
----------------------------------------------------------------------

-- Devuelve: jugador, enlace, nombreObjeto, referencia, yaLoTenia
function RR_AuraLog_Parse(msg)
	if type(msg) ~= "string" then return end
	if not string.find(msg, "recibido", 1, true) then return end
	if not string.find(msg, "referencia", 1, true) then return end

	local enlace = string.match(msg, "|c%x%x%x%x%x%x%x%x|Hitem:[^|]+|h%[[^%]]*%]|h|r")
	            or string.match(msg, "|Hitem:[^|]+|h%[[^%]]*%]|h")

	local plano = TextoPlano(msg)
	local jugador, objeto, ref, resto = string.match(plano,
		"([^%s:]+)%s+ha%s+recibido%s+el%s+%S+%s*(.-)%s*con%s+referencia:?%s*(%d+)(.*)$")

	if not jugador or not ref then return end

	jugador = string.gsub(jugador, "[%[%]]", "")
	local nombre = string.match(objeto or "", "%[(.-)%]") or Recortar(objeto)

	local arriba = string.upper(plano)
	local dup = (string.find(string.upper(resto or ""), "YA TIENE", 1, true) ~= nil)
	         or (string.find(arriba, "IMPORTANTE", 1, true) ~= nil and string.find(arriba, "IMPORTANTE", 1, true) < string.find(arriba, "RECIBIDO", 1, true))

	return jugador, enlace, nombre, ref, dup
end

local function EstaEnMiGrupo(nombre)
	if nombre == UnitName("player") then return true end
	if UnitInRaid(nombre) then return true end
	if UnitInParty(nombre) then return true end
	return false
end

-- ¿Me toca anunciar? Solo una persona por banda: el maestro despojador,
-- o el líder si el botín no es de maestro despojador.
local function SoyQuienAnuncia()
	local enBanda = GetNumRaidMembers() > 0
	local enGrupo = GetNumPartyMembers() > 0
	if not enBanda and not enGrupo then return false end
	local metodo, mlGrupo, mlBanda = GetLootMethod()
	if metodo == "master" then
		if enBanda then
			return mlBanda ~= nil and UnitIsUnit("raid" .. mlBanda, "player") and true or false
		end
		return mlGrupo == 0
	end
	if enBanda then return IsRaidLeader() and true or false end
	return IsPartyLeader() and true or false
end

local YaAnunciado = {}

local function AnunciarReferencia(jugador, enlace, nombre, ref, dup)
	if not DB().anunciarRef then return end
	if YaAnunciado[ref] then return end
	if not EstaEnMiGrupo(jugador) then return end
	if not SoyQuienAnuncia() then return end
	YaAnunciado[ref] = true
	local canal = (GetNumRaidMembers() > 0) and "RAID" or "PARTY"
	local texto = "Entregado: " .. (enlace or ("[" .. (nombre or "?") .. "]")) .. " a " .. jugador .. " - Referencia: " .. ref
	if dup then texto = texto .. " (¡ya tenía otro igual!)" end
	SendChatMessage(texto, canal)
end

function RR_AuraLog_Procesar(msg, evento)
	if not AuraListo then return end
	local db = DB()

	local jugador, enlace, nombre, ref, dup = RR_AuraLog_Parse(msg)
	if not jugador then return end

	-- anunciar en la banda la referencia del objeto entregado
	AnunciarReferencia(jugador, enlace, nombre, ref, dup)

	if not db.activo then return end

	if RaidRoll_DB and RaidRoll_DB["debug"] == true then
		Imprimir("Detectado: " .. jugador .. " / " .. (nombre or "?") .. " / ref " .. ref .. (dup and " / YA LO TENÍA" or ""))
	end

	-- el mismo aviso no se guarda dos veces
	if db.refs[ref] then return end
	if db.soloGrupo and not EstaEnMiGrupo(jugador) then return end

	if not enlace and nombre and nombre ~= "" then
		local _, l = GetItemInfo(nombre)
		enlace = l
	end

	local instancia, tipo, _, dificultad = GetInstanceInfo()
	local registro = {
		t = time(),
		fecha = date("%d/%m/%Y %H:%M:%S"),
		jugador = jugador,
		item = enlace or ("[" .. (nombre or "?") .. "]"),
		nombre = nombre,
		id = enlace and tonumber(string.match(enlace, "item:(%d+)")) or nil,
		ref = ref,
		dup = dup and true or false,
		zona = GetRealZoneText() or "",
		dificultad = (tipo == "raid" or tipo == "party") and dificultad or nil,
		anotadoPor = UnitName("player"),
		fuente = evento,
	}

	table.insert(db.registros, registro)
	db.refs[ref] = true

	while #db.registros > MAX_REGISTROS do
		local viejo = table.remove(db.registros, 1)
		if viejo and viejo.ref then db.refs[viejo.ref] = nil end
	end

	if db.avisoChat then
		Imprimir("Registrado: " .. jugador .. " recibió " .. registro.item .. " (ref. " .. ref .. ")" .. (dup and " |cFFFF4040¡ya lo tenía!|r" or ""))
	end
	if dup and db.sonidoDup then
		PlaySound("RaidWarning")
	end

	if RR_AuraLogFrame and RR_AuraLogFrame:IsShown() then
		RR_AuraLog_Refresh()
	end
	if RR_AuraPanelStats then RR_AuraPanel_UpdateStats() end
end

-- Solo mensajes generados por el servidor (no se pueden falsificar desde el chat de jugadores)
local EventosAviso = {
	"CHAT_MSG_SYSTEM",
	"CHAT_MSG_RAID_BOSS_EMOTE",
	"CHAT_MSG_RAID_BOSS_WHISPER",
	"CHAT_MSG_MONSTER_SAY",
	"CHAT_MSG_MONSTER_YELL",
	"CHAT_MSG_MONSTER_EMOTE",
	"CHAT_MSG_MONSTER_WHISPER",
}

local Escucha = CreateFrame("Frame", "RR_AuraLog_EventFrame")
for _, ev in ipairs(EventosAviso) do Escucha:RegisterEvent(ev) end
Escucha:SetScript("OnEvent", function(self, event, msg)
	RR_AuraLog_Procesar(msg, event)
end)

----------------------------------------------------------------------
-- Utilidades para estirar ventanas
----------------------------------------------------------------------

local function CursorX(frame)
	local x = GetCursorPosition()
	return x / frame:GetEffectiveScale()
end

local function ColorAgarre(g, a)
	if g.linea then g.linea:SetTexture(0.41, 0.8, 0.94, a) end
end

-- Agarre que usa el redimensionado nativo del juego (frame:StartSizing)
local function CrearAgarre(frame, punto, alSoltar)
	local g = CreateFrame("Frame", nil, frame)
	g:EnableMouse(true)
	g:SetFrameLevel(frame:GetFrameLevel() + 10)

	if punto == "LEFT" then
		g:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -36)
		g:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 20)
		g:SetWidth(8)
	elseif punto == "RIGHT" then
		g:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -36)
		g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 20)
		g:SetWidth(8)
	elseif punto == "BOTTOM" then
		g:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 20, 0)
		g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -20, 0)
		g:SetHeight(8)
	else -- BOTTOMRIGHT
		g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
		g:SetWidth(16)
		g:SetHeight(16)
		local t = g:CreateTexture(nil, "OVERLAY")
		t:SetAllPoints()
		t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
		g.icono = t
	end

	if punto ~= "BOTTOMRIGHT" then
		g.linea = g:CreateTexture(nil, "OVERLAY")
		g.linea:SetAllPoints()
		ColorAgarre(g, 0)
	end

	g:SetScript("OnEnter", function(self)
		ColorAgarre(self, 0.6)
		if self.icono then self.icono:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight") end
	end)
	g:SetScript("OnLeave", function(self)
		if not self.activo then ColorAgarre(self, 0) end
		if self.icono then self.icono:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up") end
	end)
	g:SetScript("OnMouseDown", function(self, boton)
		if boton == "LeftButton" then
			self.activo = true
			frame:StartSizing(punto)
		end
	end)
	g:SetScript("OnMouseUp", function(self)
		self.activo = false
		ColorAgarre(self, 0)
		frame:StopMovingOrSizing()
		if alSoltar then alSoltar() end
	end)
	return g
end

-- Agarre que cambia un valor (por ejemplo, el ancho extra de la ventana de tiradas)
local function CrearAgarreValor(frame, lado, leerValor, ponerValor)
	local g = CreateFrame("Frame", nil, frame)
	g:EnableMouse(true)
	g:SetFrameLevel(frame:GetFrameLevel() + 10)
	g:SetWidth(8)
	if lado == "LEFT" then
		g:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -30)
		g:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 12)
	else
		g:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -30)
		g:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 12)
	end
	g.linea = g:CreateTexture(nil, "OVERLAY")
	g.linea:SetAllPoints()
	ColorAgarre(g, 0)

	g:SetScript("OnEnter", function(self)
		ColorAgarre(self, 0.6)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText("Arrastra para hacer la ventana más ancha o más angosta")
		GameTooltip:Show()
	end)
	g:SetScript("OnLeave", function(self)
		if not self.activo then ColorAgarre(self, 0) end
		GameTooltip:Hide()
	end)
	g:SetScript("OnMouseDown", function(self, boton)
		if boton ~= "LeftButton" then return end
		-- se fija el lado contrario para que el borde siga al ratón
		local izq, der, arriba = frame:GetLeft(), frame:GetRight(), frame:GetTop()
		if izq and arriba then
			frame:ClearAllPoints()
			if lado == "LEFT" then
				frame:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", der, arriba)
			else
				frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", izq, arriba)
			end
		end
		self.activo = true
		self.x0 = CursorX(frame)
		self.v0 = leerValor()
	end)
	g:SetScript("OnMouseUp", function(self)
		self.activo = false
		ColorAgarre(self, 0)
	end)
	g:SetScript("OnHide", function(self) self.activo = false end)
	g:SetScript("OnUpdate", function(self)
		if not self.activo then return end
		local dx = CursorX(frame) - self.x0
		if lado == "LEFT" then dx = -dx end
		ponerValor(self.v0 + dx)
	end)
	return g
end

----------------------------------------------------------------------
-- Ventana de tiradas y ventana de botín: estirar hacia los lados
----------------------------------------------------------------------

local function PJ()
	return RaidRoll_DBPC and RaidRoll_DBPC[UnitName("player")]
end

local function AplicarAnchoTiradas(v)
	local pc = PJ()
	if not pc then return end
	v = math.floor(math.max(0, math.min(400, v)))
	if pc["RR_ExtraWidth"] == v then return end
	pc["RR_ExtraWidth"] = v
	if RaidRoll_ExtraWidth_Slider then RaidRoll_ExtraWidth_Slider:SetValue(v) end
	pc["RR_ExtraWidth"] = v
	if RaidRoll_CheckButton_Update_Panel then RaidRoll_CheckButton_Update_Panel() end
	if RR_RollFrame_SortOutSize then RR_RollFrame_SortOutSize() end
end

local function PrepararVentanaTiradas()
	if not RR_RollFrame then return end
	if RaidRoll_ExtraWidth_Slider then
		RaidRoll_ExtraWidth_Slider:SetMinMaxValues(0, 400)
		_G["RaidRoll_ExtraWidth_SliderHigh"]:SetText("400")
	end
	local leer = function() local pc = PJ(); return pc and pc["RR_ExtraWidth"] or 0 end
	CrearAgarreValor(RR_RollFrame, "LEFT", leer, AplicarAnchoTiradas)
	CrearAgarreValor(RR_RollFrame, "RIGHT", leer, AplicarAnchoTiradas)

	-- el cuadro de opciones de abajo acompaña el ancho
	if RR_BottomFrame then
		local function AjustarAbajo()
			RR_BottomFrame:SetWidth(math.max(180, (RR_RollFrame:GetWidth() or 215) - 35))
		end
		RR_RollFrame:HookScript("OnSizeChanged", AjustarAbajo)
		AjustarAbajo()
	end
end

local function AjustarVentanaBotin()
	if not RR_LOOT_FRAME then return end
	local w = RR_LOOT_FRAME:GetWidth() or 245
	for i = 1, 4 do
		local fs = _G["RR_Loot_Name_String" .. i]
		if fs then fs:SetWidth(math.max(170, w - 75)) end
	end
end

local function PrepararVentanaBotin()
	if not (RR_LOOT_FRAME and RaidRoll_LootTrackerLoaded == true) then return end
	RR_LOOT_FRAME:SetResizable(true)
	RR_LOOT_FRAME:SetMinResize(245, 290)
	RR_LOOT_FRAME:SetMaxResize(900, 290)
	if RaidRoll_DB and RaidRoll_DB["AuraAnchoBotin"] then
		RR_LOOT_FRAME:SetWidth(RaidRoll_DB["AuraAnchoBotin"])
	end
	local guardar = function()
		RR_LOOT_FRAME:SetHeight(290)
		RaidRoll_DB["AuraAnchoBotin"] = math.floor(RR_LOOT_FRAME:GetWidth())
		AjustarVentanaBotin()
	end
	CrearAgarre(RR_LOOT_FRAME, "LEFT", guardar)
	CrearAgarre(RR_LOOT_FRAME, "RIGHT", guardar)
	RR_LOOT_FRAME:HookScript("OnSizeChanged", AjustarVentanaBotin)
	AjustarVentanaBotin()
end

----------------------------------------------------------------------
-- Aviso de banda y cuenta atrás grande en pantalla
----------------------------------------------------------------------

-- Canal para los avisos de 10 s / 5 s y del ganador cuando estás en banda
function RR_Aura_CanalBanda()
	if DB().avisoBanda and (IsRaidLeader() or IsRaidOfficer()) then
		return "RAID_WARNING"
	end
	return "RAID"
end

local Cuenta

local function GuardarPosCuenta()
	local p, _, rp, x, y = Cuenta:GetPoint()
	DB().cuentaPos = { p = p, rp = rp, x = x, y = y }
end

local function PonerPosCuenta()
	local pos = DB().cuentaPos
	Cuenta:ClearAllPoints()
	if pos and pos.p then
		Cuenta:SetPoint(pos.p, UIParent, pos.rp or pos.p, pos.x or 0, pos.y or 0)
	else
		Cuenta:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

local function CrearCuenta()
	local f = CreateFrame("Frame", "RR_AuraCuentaFrame", UIParent)
	f:SetWidth(520)
	f:SetHeight(130)
	f:SetFrameStrata("HIGH")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:EnableMouse(false)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		GuardarPosCuenta()
	end)
	f:SetScript("OnMouseUp", function(self, boton)
		if boton == "RightButton" and self.modo == "prueba" then
			self.modo = "fin"
			self.ocultarEn = GetTime()
		end
	end)

	f.fondo = f:CreateTexture(nil, "BACKGROUND")
	f.fondo:SetAllPoints()
	f.fondo:SetTexture(0, 0, 0, 0)

	f.num = f:CreateFontString(nil, "OVERLAY")
	f.num:SetFont(STANDARD_TEXT_FONT, 60, "THICKOUTLINE")
	f.num:SetPoint("TOP", f, "TOP", 0, -4)

	f.txt = f:CreateFontString(nil, "OVERLAY")
	f.txt:SetFont(STANDARD_TEXT_FONT, 22, "OUTLINE")
	f.txt:SetPoint("TOP", f.num, "BOTTOM", 0, -8)
	f.txt:SetWidth(900)
	f.txt:SetTextColor(1, 1, 1)

	f:SetScript("OnUpdate", function(self)
		local ahora = GetTime()
		if self.modo == "cuenta" or self.modo == "prueba" then
			local resta = self.fin - ahora
			if resta > 0 then
				local n = math.ceil(resta)
				local color = "|cFFFFD100"
				if n <= 3 then color = "|cFFFF3030" elseif n <= 5 then color = "|cFFFF9020" end
				self.num:SetText(color .. n .. "|r")
				-- pequeño "latido" en cada segundo
				local frac = resta - math.floor(resta)
				self.num:SetAlpha(0.55 + 0.45 * frac)
			else
				self.num:SetAlpha(1)
				if self.modo == "prueba" then
					RR_Aura_MostrarGanador("Ozmage ganó [Objeto de prueba] con 100.", true)
				else
					self.modo = "espera"
					self.num:SetText("|cFFFF3030¡Tiempo!|r")
					self.txt:SetText("Esperando al ganador...")
					self.ocultarEn = ahora + 6
				end
			end
		elseif self.modo == "espera" or self.modo == "ganador" or self.modo == "fin" then
			if ahora >= self.ocultarEn then
				local a = 1 - (ahora - self.ocultarEn)
				if a <= 0 then
					self:SetAlpha(1)
					self.modo = nil
					self:EnableMouse(false)
					self.fondo:SetTexture(0, 0, 0, 0)
					self:Hide()
				else
					self:SetAlpha(a)
				end
			end
		end
	end)

	f:Hide()
	Cuenta = f
	PonerPosCuenta()
	f:SetScale(DB().cuentaEscala or 1)
	return f
end

function RR_Aura_IniciarCuenta(segundos)
	if not DB().cuentaPantalla then return end
	local f = Cuenta or CrearCuenta()
	if f.modo == "prueba" then return end
	f.modo = "cuenta"
	f.fin = GetTime() + segundos
	f.inicio = GetTime()
	f.num:SetAlpha(1)
	f.txt:SetText("Las tiradas terminan en...")
	f:SetAlpha(1)
	f:Show()
end

function RR_Aura_MostrarGanador(msg, deprueba)
	if not DB().cuentaPantalla and not deprueba then return end
	local f = Cuenta or CrearCuenta()
	local plano = msg
	local nombre, resto = string.match(plano, "^(%S+) ganó (.*)$")
	if not nombre then nombre = string.match(plano, ">>> (.-) ¡gana! <<<") end

	if string.find(plano, "No hay ganador", 1, true) then
		f.num:SetText("|cFFAAAAAASin ganador|r")
		f.txt:SetText(msg)
	elseif nombre then
		f.num:SetText("|cFFFFD100¡" .. nombre .. " gana!|r")
		f.txt:SetText(resto and ("|cFFFFFFFF" .. resto .. "|r") or "")
	else
		f.num:SetText("|cFFFFD100¡Ganador!|r")
		f.txt:SetText(msg)
	end
	f.num:SetAlpha(1)
	f:SetAlpha(1)
	f.modo = deprueba and "fin" or "ganador"
	f.ocultarEn = GetTime() + (deprueba and 6 or 7)
	f:Show()
	if not deprueba then PlaySound("LEVELUPSOUND") end
end

-- Modo prueba: cuenta de 10 s que se puede arrastrar para colocarla
function RR_Aura_ProbarCuenta()
	local f = Cuenta or CrearCuenta()
	f.modo = "prueba"
	f.fin = GetTime() + 10
	f.inicio = GetTime()
	f.txt:SetText("Prueba: arrástrala para moverla · clic derecho para cerrar")
	f.fondo:SetTexture(0.1, 0.4, 0.7, 0.35)
	f:EnableMouse(true)
	f:SetAlpha(1)
	f:Show()
end

local function CuentaReciente()
	return Cuenta and Cuenta.inicio and (GetTime() - Cuenta.inicio) < 45
end

local function ProcesarChatCuenta(msg, autor)
	if type(msg) ~= "string" then return end
	local L = RAIDROLL_LOCALE
	if string.find(msg, L["Rolling_Ends_in_10_Sec"], 1, true) or string.find(msg, "Rolling ends in 10 seconds", 1, true) then
		RR_Aura_IniciarCuenta(10)
	elseif string.find(msg, L["Rolling_Ends_in_5_Sec"], 1, true) or string.find(msg, "Rolling ends in 5 seconds", 1, true) then
		RR_Aura_IniciarCuenta(5)
	elseif string.find(msg, " ganó ", 1, true) or string.find(msg, "No hay ganador para", 1, true) then
		if CuentaReciente() or autor == UnitName("player") then
			RR_Aura_MostrarGanador(msg)
		end
	elseif string.find(msg, ">>> ", 1, true) and string.find(msg, L["Wins"], 1, true) then
		RR_Aura_MostrarGanador(msg)
	end
end

local EscuchaCuenta = CreateFrame("Frame", "RR_AuraCuenta_EventFrame")
for _, ev in ipairs({ "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
	"CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_SAY" }) do
	EscuchaCuenta:RegisterEvent(ev)
end
EscuchaCuenta:SetScript("OnEvent", function(self, event, msg, autor)
	if not AuraListo then return end
	ProcesarChatCuenta(msg, autor)
end)

----------------------------------------------------------------------
-- Ventana del registro (se puede estirar y las columnas se ajustan)
----------------------------------------------------------------------

local Filtrados = {}

local COLUMNAS = {
	fecha   = { titulo = "Fecha",      ancho = 118 },
	jugador = { titulo = "Jugador",    ancho = 95 },
	item    = { titulo = "Objeto",     ancho = 215 },
	ref     = { titulo = "Referencia", ancho = 82 },
	aviso   = { titulo = "Aviso",      ancho = 80 },
	zona    = { titulo = "Zona",       ancho = 160 },
}
local ORDEN_DEFECTO = { "fecha", "jugador", "item", "ref", "aviso", "zona" }
local SEP = 4          -- espacio entre columnas
local MIN_COL = 40

local function Columnas()
	local c = DB().columnas
	if type(c.anchos) ~= "table" then c.anchos = {} end
	local ok = type(c.orden) == "table" and #c.orden == #ORDEN_DEFECTO
	if ok then
		local visto = {}
		for _, k in ipairs(c.orden) do
			if not COLUMNAS[k] or visto[k] then ok = false end
			visto[k] = true
		end
	end
	if not ok then
		c.orden = {}
		for i, k in ipairs(ORDEN_DEFECTO) do c.orden[i] = k end
	end
	for k, def in pairs(COLUMNAS) do
		if type(c.anchos[k]) ~= "number" then c.anchos[k] = def.ancho end
	end
	return c
end

local function CoincideFiltro(r, filtro, soloDup)
	if soloDup and not r.dup then return false end
	if filtro == "" then return true end
	local function contiene(s)
		return s and string.find(string.lower(s), filtro, 1, true) ~= nil
	end
	return contiene(r.jugador) or contiene(r.nombre) or contiene(r.ref)
	    or contiene(r.zona) or contiene(r.fecha) or contiene(r.dificultad)
end

local function ConstruirFiltro()
	local db = DB()
	local filtro = ""
	if RR_AuraLogSearch then filtro = string.lower(Recortar(RR_AuraLogSearch:GetText() or "")) end
	local soloDup = RR_AuraLogSoloDup and RR_AuraLogSoloDup:GetChecked() and true or false

	for k in pairs(Filtrados) do Filtrados[k] = nil end
	for i = #db.registros, 1, -1 do -- los más nuevos primero
		local r = db.registros[i]
		if CoincideFiltro(r, filtro, soloDup) then
			Filtrados[#Filtrados + 1] = r
		end
	end
end

function RR_AuraLog_Refresh()
	local f = RR_AuraLogFrame
	if not f or not f.numFilas then return end
	ConstruirFiltro()

	local total = #DB().registros
	local offset = FauxScrollFrame_GetOffset(RR_AuraLogScroll)

	for i = 1, #f.filas do
		local fila = f.filas[i]
		local r = (i <= f.numFilas) and Filtrados[i + offset] or nil
		if r then
			fila.registro = r
			fila.cols.fecha:SetText(r.fecha or "")
			fila.cols.jugador:SetText(r.jugador or "")
			fila.itemTexto:SetText(r.item or "")
			fila.cols.ref:SetText(r.ref or "")
			local zona = r.zona or ""
			if r.dificultad and r.dificultad ~= "" then zona = zona .. " (" .. r.dificultad .. ")" end
			fila.cols.zona:SetText(zona)
			if r.dup then
				fila.cols.aviso:SetText("|cFFFF4040¡Ya lo tenía!|r")
				fila.fondo:SetTexture(0.6, 0.05, 0.05, 0.35)
			else
				fila.cols.aviso:SetText("")
				if i % 2 == 0 then
					fila.fondo:SetTexture(1, 1, 1, 0.05)
				else
					fila.fondo:SetTexture(0, 0, 0, 0)
				end
			end
			fila:Show()
		else
			fila.registro = nil
			fila:Hide()
		end
	end

	FauxScrollFrame_Update(RR_AuraLogScroll, #Filtrados, f.numFilas, ALTO_FILA)

	if #Filtrados == total then
		f.contador:SetText(total .. " registros")
	else
		f.contador:SetText(#Filtrados .. " de " .. total .. " registros")
	end
end

local function TextoFila(padre, plantilla)
	local fs = padre:CreateFontString(nil, "ARTWORK", plantilla or "GameFontHighlightSmall")
	fs:SetHeight(ALTO_FILA)
	fs:SetJustifyH("LEFT")
	return fs
end

local function CrearFila(f, i)
	local fila = CreateFrame("Button", nil, f)
	fila:SetHeight(ALTO_FILA)
	fila:SetPoint("TOPLEFT", f.cab, "BOTTOMLEFT", 0, -2 - (i - 1) * ALTO_FILA)

	fila.fondo = fila:CreateTexture(nil, "BACKGROUND")
	fila.fondo:SetAllPoints()
	fila.fondo:SetTexture(0, 0, 0, 0)

	local hl = fila:CreateTexture(nil, "HIGHLIGHT")
	hl:SetAllPoints()
	hl:SetTexture(0.2, 0.5, 0.8, 0.25)

	fila.cols = {
		fecha = TextoFila(fila),
		jugador = TextoFila(fila, "GameFontNormalSmall"),
		ref = TextoFila(fila),
		aviso = TextoFila(fila),
		zona = TextoFila(fila),
	}

	-- el objeto es un botón propio: muestra la descripción y se enlaza con Mayús+clic
	local item = CreateFrame("Button", nil, fila)
	item:SetHeight(ALTO_FILA)
	fila.cols.item = item
	fila.itemTexto = item:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	fila.itemTexto:SetAllPoints()
	fila.itemTexto:SetJustifyH("LEFT")
	item:SetScript("OnEnter", function(self)
		local r = fila.registro
		if r and r.item and string.find(r.item, "item:", 1, true) then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetHyperlink(string.match(r.item, "(item:[%d:%-]+)"))
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Referencia: " .. (r.ref or "?"), 1, 1, 1)
			GameTooltip:AddLine("Mayús + clic: enlazar en el chat", 0.6, 0.6, 0.6)
			GameTooltip:Show()
		end
	end)
	item:SetScript("OnLeave", function() GameTooltip:Hide() end)
	item:SetScript("OnClick", function()
		local r = fila.registro
		if r and IsShiftKeyDown() and r.item then
			ChatEdit_InsertLink(r.item)
		end
	end)

	fila:SetScript("OnClick", function()
		local r = fila.registro
		if r and IsShiftKeyDown() then
			ChatEdit_InsertLink(r.jugador .. " - " .. (r.item or "") .. " - ref. " .. (r.ref or ""))
		end
	end)

	f.filas[i] = fila
	return fila
end

local LayoutRegistro

local function MoverColumna(clave, dir)
	local c = Columnas()
	for i, k in ipairs(c.orden) do
		if k == clave then
			local j = i + dir
			if j >= 1 and j <= #c.orden then
				c.orden[i], c.orden[j] = c.orden[j], c.orden[i]
				LayoutRegistro()
			end
			return
		end
	end
end

local function CrearCabecera(f)
	local cab = CreateFrame("Frame", nil, f)
	cab:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -72)
	cab:SetHeight(ALTO_FILA)
	f.cab = cab
	f.titulosCol = {}
	f.divisores = {}

	for clave, def in pairs(COLUMNAS) do
		local b = CreateFrame("Button", nil, cab)
		b:SetHeight(ALTO_FILA)
		b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		local fs = b:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
		fs:SetAllPoints()
		fs:SetJustifyH("LEFT")
		fs:SetText(def.titulo)
		local hl = b:CreateTexture(nil, "HIGHLIGHT")
		hl:SetAllPoints()
		hl:SetTexture(1, 1, 1, 0.08)
		b:SetScript("OnClick", function(self, boton)
			if boton == "RightButton" then
				MoverColumna(clave, IsShiftKeyDown() and 1 or -1)
			end
		end)
		b:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText(def.titulo)
			GameTooltip:AddLine("Arrastra la rayita de la derecha para cambiar el ancho.", 1, 1, 1)
			GameTooltip:AddLine("Clic derecho: mover a la izquierda.", 1, 1, 1)
			GameTooltip:AddLine("Mayús + clic derecho: mover a la derecha.", 1, 1, 1)
			GameTooltip:Show()
		end)
		b:SetScript("OnLeave", function() GameTooltip:Hide() end)
		f.titulosCol[clave] = b

		-- divisor que se arrastra para cambiar el ancho de esta columna
		local d = CreateFrame("Frame", nil, cab)
		d:SetWidth(8)
		d:SetHeight(ALTO_FILA + 4)
		d:EnableMouse(true)
		d:SetFrameLevel(cab:GetFrameLevel() + 5)
		d.linea = d:CreateTexture(nil, "OVERLAY")
		d.linea:SetWidth(2)
		d.linea:SetPoint("TOP")
		d.linea:SetPoint("BOTTOM")
		d.linea:SetTexture(1, 1, 1, 0.3)
		d:SetScript("OnEnter", function(self) self.linea:SetTexture(0.41, 0.8, 0.94, 1) end)
		d:SetScript("OnLeave", function(self) if not self.activo then self.linea:SetTexture(1, 1, 1, 0.3) end end)
		d:SetScript("OnMouseDown", function(self, boton)
			if boton ~= "LeftButton" then return end
			self.activo = true
			self.x0 = CursorX(f)
			self.w0 = Columnas().anchos[clave]
		end)
		d:SetScript("OnMouseUp", function(self)
			self.activo = false
			self.linea:SetTexture(1, 1, 1, 0.3)
		end)
		d:SetScript("OnHide", function(self) self.activo = false end)
		d:SetScript("OnUpdate", function(self)
			if not self.activo then return end
			local c = Columnas()
			-- la última columna siempre ocupa lo que sobra; las demás no pueden comérsela
			local otros = 0
			for i = 1, #c.orden - 1 do
				local k = c.orden[i]
				if k ~= clave then otros = otros + c.anchos[k] + SEP end
			end
			local maximo = (f.anchoFila or 700) - otros - SEP - 8 - 60
			local w = math.floor(self.w0 + CursorX(f) - self.x0)
			w = math.max(MIN_COL, math.min(maximo, w))
			if w ~= c.anchos[clave] then
				c.anchos[clave] = w
				LayoutRegistro()
			end
		end)
		f.divisores[clave] = d
	end

	local linea = f:CreateTexture(nil, "ARTWORK")
	linea:SetTexture(1, 1, 1, 0.25)
	linea:SetHeight(1)
	linea:SetPoint("TOPLEFT", cab, "BOTTOMLEFT", 0, 0)
	linea:SetPoint("TOPRIGHT", cab, "BOTTOMRIGHT", 0, 0)
end

LayoutRegistro = function()
	local f = RR_AuraLogFrame
	if not f then return end
	local c = Columnas()

	local anchoFila = math.floor((f:GetWidth() or 820) - 60)
	f.anchoFila = anchoFila
	f.cab:SetWidth(anchoFila)

	-- cuántas filas entran según el alto de la ventana
	local alto = f:GetHeight() or 470
	local n = math.max(5, math.floor((alto - 72 - ALTO_FILA - 2 - 70) / ALTO_FILA))
	f.numFilas = n
	for i = #f.filas + 1, n do CrearFila(f, i) end
	for i = 1, #f.filas do f.filas[i]:SetWidth(anchoFila) end

	local x = 8
	for idx, clave in ipairs(c.orden) do
		local ultima = (idx == #c.orden)
		local w = ultima and math.max(50, anchoFila - x - 4) or c.anchos[clave]

		local t = f.titulosCol[clave]
		t:ClearAllPoints()
		t:SetPoint("LEFT", f.cab, "LEFT", x, 0)
		t:SetWidth(w)

		local d = f.divisores[clave]
		d:ClearAllPoints()
		if ultima then
			d:Hide()
		else
			d:SetPoint("CENTER", f.cab, "LEFT", x + w + SEP / 2, 0)
			d:Show()
		end

		for i = 1, #f.filas do
			local celda = f.filas[i].cols[clave]
			celda:ClearAllPoints()
			celda:SetPoint("LEFT", f.filas[i], "LEFT", x, 0)
			celda:SetWidth(w)
		end
		x = x + w + SEP
	end

	RR_AuraLogScroll:ClearAllPoints()
	RR_AuraLogScroll:SetPoint("TOPLEFT", f.filas[1], "TOPLEFT", 0, 0)
	RR_AuraLogScroll:SetPoint("BOTTOMRIGHT", f.filas[n], "BOTTOMRIGHT", -2, 0)

	RR_AuraLog_Refresh()
end

-- Exportar / guardar en archivo ---------------------------------------

local function LineasExportacion()
	ConstruirFiltro()
	local lineas = { "Fecha;Jugador;Objeto;ID objeto;Referencia;Ya lo tenía;Zona;Dificultad;Anotado por" }
	for i = #Filtrados, 1, -1 do -- de más viejo a más nuevo
		local r = Filtrados[i]
		lineas[#lineas + 1] = table.concat({
			r.fecha or "", r.jugador or "", r.nombre or "", r.id and tostring(r.id) or "",
			r.ref or "", r.dup and "SI" or "NO", r.zona or "", r.dificultad or "", r.anotadoPor or "",
		}, ";")
	end
	return lineas
end

function RR_AuraLog_GuardarArchivo()
	local lineas = LineasExportacion()
	DB().exportado = { fecha = date("%d/%m/%Y %H:%M:%S"), lineas = lineas }
	StaticPopup_Show("RR_AURALOG_RECARGAR", tostring(#lineas - 1))
end

StaticPopupDialogs["RR_AURALOG_RECARGAR"] = {
	text = "Se prepararon %s registros para guardar en archivo.\n\n" ..
		"El juego solo los escribe en el disco al recargar la interfaz (o al salir).\n" ..
		"Después, con el juego abierto o cerrado, haz doble clic en\n" ..
		"|cFFFFF569Interface\\AddOns\\RaidRoll\\Exportar_registro.bat|r\n" ..
		"y aparecerán en tu Escritorio como .txt y .csv.\n\n¿Recargar la interfaz ahora?",
	button1 = "Recargar ahora",
	button2 = "Más tarde",
	OnAccept = function() ReloadUI() end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

local function CrearVentanaExportar()
	local f = CreateFrame("Frame", "RR_AuraLogExport", UIParent)
	f:SetWidth(640)
	f:SetHeight(420)
	f:SetPoint("CENTER")
	f:SetFrameStrata("FULLSCREEN_DIALOG")
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetResizable(true)
	f:SetMinResize(420, 260)
	f:SetMaxResize(1600, 1000)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, "RR_AuraLogExport")

	local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	t:SetPoint("TOP", 0, -18)
	t:SetText("Exportar registro: Ctrl+C para copiar, o «Guardar en archivo»")

	local cerrar = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	cerrar:SetPoint("TOPRIGHT", -4, -4)

	local sf = CreateFrame("ScrollFrame", "RR_AuraLogExportScroll", f, "UIPanelScrollFrameTemplate")
	sf:SetPoint("TOPLEFT", 20, -40)
	sf:SetPoint("BOTTOMRIGHT", -40, 50)

	local eb = CreateFrame("EditBox", "RR_AuraLogExportEdit", sf)
	eb:SetMultiLine(true)
	eb:SetMaxLetters(0)
	eb:SetFontObject(ChatFontNormal)
	eb:SetWidth(570)
	eb:SetHeight(300)
	eb:SetAutoFocus(false)
	eb:SetScript("OnEscapePressed", function() f:Hide() end)
	sf:SetScrollChild(eb)
	f.edit = eb

	f:SetScript("OnSizeChanged", function(self, w)
		eb:SetWidth(math.max(100, (w or self:GetWidth()) - 70))
	end)

	local guardar = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	guardar:SetWidth(150)
	guardar:SetHeight(22)
	guardar:SetPoint("BOTTOMLEFT", 20, 18)
	guardar:SetText("Guardar en archivo")
	guardar:SetScript("OnClick", RR_AuraLog_GuardarArchivo)
	guardar:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText("Guardar en archivo")
		GameTooltip:AddLine("Guarda lo que ves en los datos del addon y recarga la interfaz.", 1, 1, 1, true)
		GameTooltip:AddLine("Luego ejecuta Exportar_registro.bat (carpeta AddOns\\RaidRoll)", 1, 1, 1, true)
		GameTooltip:AddLine("y tendrás el .txt y el .csv en el Escritorio.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	guardar:SetScript("OnLeave", function() GameTooltip:Hide() end)

	local sel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	sel:SetWidth(120)
	sel:SetHeight(22)
	sel:SetPoint("LEFT", guardar, "RIGHT", 6, 0)
	sel:SetText("Seleccionar todo")
	sel:SetScript("OnClick", function() eb:SetFocus(); eb:HighlightText() end)

	local c2 = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	c2:SetWidth(90)
	c2:SetHeight(22)
	c2:SetPoint("BOTTOMRIGHT", -20, 18)
	c2:SetText("Cerrar")
	c2:SetScript("OnClick", function() f:Hide() end)

	CrearAgarre(f, "BOTTOMRIGHT")
	CrearAgarre(f, "RIGHT")
	CrearAgarre(f, "LEFT")

	f:Hide()
	return f
end

function RR_AuraLog_Exportar()
	local f = RR_AuraLogExport or CrearVentanaExportar()
	f.edit:SetText(table.concat(LineasExportacion(), "\n"))
	f:Show()
	f.edit:SetFocus()
	f.edit:HighlightText()
end

-- Ventana principal del registro --------------------------------------

local function GuardarTamRegistro()
	local f = RR_AuraLogFrame
	DB().ventana = { w = math.floor(f:GetWidth()), h = math.floor(f:GetHeight()) }
end

local function CrearVentanaRegistro()
	local db = DB()
	local f = CreateFrame("Frame", "RR_AuraLogFrame", UIParent)
	f:SetWidth(db.ventana and db.ventana.w or 820)
	f:SetHeight(db.ventana and db.ventana.h or 470)
	f:SetPoint("CENTER")
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
		edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
		tile = true, tileSize = 32, edgeSize = 32,
		insets = { left = 11, right = 12, top = 12, bottom = 11 },
	})
	f:EnableMouse(true)
	f:SetMovable(true)
	f:SetResizable(true)
	f:SetMinResize(640, 300)
	f:SetMaxResize(1800, 1100)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", f.StartMoving)
	f:SetScript("OnDragStop", f.StopMovingOrSizing)
	tinsert(UISpecialFrames, "RR_AuraLogFrame")
	f.filas = {}

	-- logo grande y transparente de fondo
	RR_Aura_AddLogo(f, 0.18, 60)

	local titulo = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	titulo:SetPoint("TOP", 0, -18)
	titulo:SetText("Registro de botín - |cFF69CCF0Comunidad Aura|r")

	local cerrarX = CreateFrame("Button", nil, f, "UIPanelCloseButton")
	cerrarX:SetPoint("TOPRIGHT", -4, -4)

	-- Buscar
	local lbl = f:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	lbl:SetPoint("TOPLEFT", 22, -48)
	lbl:SetText("Buscar:")

	local search = CreateFrame("EditBox", "RR_AuraLogSearch", f, "InputBoxTemplate")
	search:SetWidth(200)
	search:SetHeight(20)
	search:SetPoint("LEFT", lbl, "RIGHT", 12, 0)
	search:SetAutoFocus(false)
	search:SetScript("OnTextChanged", function()
		if not (RR_AuraLogScroll and f.numFilas) then return end
		FauxScrollFrame_SetOffset(RR_AuraLogScroll, 0)
		RR_AuraLogScrollScrollBar:SetValue(0)
		RR_AuraLog_Refresh()
	end)
	search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

	local ayuda = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	ayuda:SetPoint("LEFT", search, "RIGHT", 8, 0)
	ayuda:SetText("(jugador, objeto, referencia, zona o fecha)")

	local soloDup = CreateFrame("CheckButton", "RR_AuraLogSoloDup", f, "UICheckButtonTemplate")
	soloDup:SetWidth(22)
	soloDup:SetHeight(22)
	soloDup:SetPoint("TOPRIGHT", -190, -44)
	_G["RR_AuraLogSoloDupText"]:SetText("Solo los que ya lo tenían")
	soloDup:SetScript("OnClick", function()
		FauxScrollFrame_SetOffset(RR_AuraLogScroll, 0)
		RR_AuraLogScrollScrollBar:SetValue(0)
		RR_AuraLog_Refresh()
	end)

	CrearCabecera(f)

	local scroll = CreateFrame("ScrollFrame", "RR_AuraLogScroll", f, "FauxScrollFrameTemplate")
	scroll:SetScript("OnVerticalScroll", function(self, offset)
		FauxScrollFrame_OnVerticalScroll(self, offset, ALTO_FILA, RR_AuraLog_Refresh)
	end)

	-- Pie
	f.contador = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	f.contador:SetPoint("BOTTOMLEFT", 24, 24)

	local btnCerrar = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	btnCerrar:SetWidth(90)
	btnCerrar:SetHeight(22)
	btnCerrar:SetPoint("BOTTOMRIGHT", -26, 18)
	btnCerrar:SetText("Cerrar")
	btnCerrar:SetScript("OnClick", function() f:Hide() end)

	local btnBorrar = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	btnBorrar:SetWidth(120)
	btnBorrar:SetHeight(22)
	btnBorrar:SetPoint("RIGHT", btnCerrar, "LEFT", -6, 0)
	btnBorrar:SetText("Borrar registro")
	btnBorrar:SetScript("OnClick", function() StaticPopup_Show("RR_AURALOG_BORRAR") end)

	local btnExportar = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	btnExportar:SetWidth(90)
	btnExportar:SetHeight(22)
	btnExportar:SetPoint("RIGHT", btnBorrar, "LEFT", -6, 0)
	btnExportar:SetText("Exportar")
	btnExportar:SetScript("OnClick", RR_AuraLog_Exportar)

	local btnCols = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
	btnCols:SetWidth(140)
	btnCols:SetHeight(22)
	btnCols:SetPoint("RIGHT", btnExportar, "LEFT", -6, 0)
	btnCols:SetText("Columnas por defecto")
	btnCols:SetScript("OnClick", function()
		DB().columnas = {}
		LayoutRegistro()
	end)

	local nota = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	nota:SetPoint("BOTTOM", 0, 46)
	nota:SetText(RR_AURA_CREDITO .. "  ·  Estira la ventana desde los bordes o la esquina")

	CrearAgarre(f, "LEFT", GuardarTamRegistro)
	CrearAgarre(f, "RIGHT", GuardarTamRegistro)
	CrearAgarre(f, "BOTTOM", GuardarTamRegistro)
	CrearAgarre(f, "BOTTOMRIGHT", GuardarTamRegistro)

	f:HookScript("OnSizeChanged", function() LayoutRegistro() end)
	f:HookScript("OnShow", function() LayoutRegistro() end)
	LayoutRegistro()
	f:Hide()
	return f
end

StaticPopupDialogs["RR_AURALOG_BORRAR"] = {
	text = "¿Borrar TODO el registro de botín de Aura?\nNo se puede deshacer.",
	button1 = "Sí, borrar",
	button2 = "Cancelar",
	OnAccept = function()
		local db = DB()
		db.registros = {}
		db.refs = {}
		Imprimir("Registro de botín borrado.")
		if RR_AuraLogFrame and RR_AuraLogFrame:IsShown() then RR_AuraLog_Refresh() end
		if RR_AuraPanelStats then RR_AuraPanel_UpdateStats() end
	end,
	timeout = 0,
	whileDead = true,
	hideOnEscape = true,
}

function RR_AuraLog_Toggle()
	local f = RR_AuraLogFrame or CrearVentanaRegistro()
	if f:IsShown() then f:Hide() else f:Show() end
end

----------------------------------------------------------------------
-- Opciones: "Registro de botín", "Cuenta atrás" y "Acerca de"
----------------------------------------------------------------------

local function Casilla(padre, nombre, texto, y, clave, ayudaTexto)
	local c = CreateFrame("CheckButton", nombre, padre, "UICheckButtonTemplate")
	c:SetWidth(22)
	c:SetHeight(22)
	c:SetPoint("TOPLEFT", padre, "TOPLEFT", 20, y)
	_G[nombre .. "Text"]:SetText("|cFFFFFFFF" .. texto)
	c:SetScript("OnShow", function(self) self:SetChecked(DB()[clave]) end)
	c:SetScript("OnClick", function(self) DB()[clave] = self:GetChecked() and true or false end)
	if ayudaTexto then
		c:SetScript("OnEnter", function(self)
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			GameTooltip:SetText(ayudaTexto, 1, 1, 1, 1, true)
			GameTooltip:Show()
		end)
		c:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	return c
end

function RR_AuraPanel_UpdateStats()
	if not RR_AuraPanelStats then return end
	local db = DB()
	local n, dups = #db.registros, 0
	for _, r in ipairs(db.registros) do if r.dup then dups = dups + 1 end end
	RR_AuraPanelStats:SetText("Registros guardados: |cFFFFFFFF" .. n .. "|r     Con aviso «ya lo tenía»: |cFFFF4040" .. dups .. "|r")
end

local function CrearPanelRegistro()
	local p = CreateFrame("Frame", "RaidRoll_AuraLogPanel", UIParent)
	p.name = "Registro de botín"
	p.parent = "Raid Roll"
	InterfaceOptions_AddCategory(p)

	RR_Aura_AddLogo(p, 0.12, 80)

	local t = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("Registro de botín - |cFF69CCF0Comunidad Aura|r")

	local d = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
	d:SetWidth(560)
	d:SetJustifyH("LEFT")
	d:SetText("Guarda los avisos del servidor de Aura cuando alguien recibe un objeto, por ejemplo:\n" ..
		"|cFFFFFF00IMPORTANTE: Fulano ha recibido el item: [Objeto] con referencia: 2634394787 , YA TIENE OTRO ITEM IGUAL...|r\n" ..
		"Se guarda la fecha, el jugador, el objeto, la referencia, la zona y si ya lo tenía. El registro es común a todos tus personajes.")

	Casilla(p, "RR_AuraOpt_Activo", "Registrar los avisos de botín de Aura", -110, "activo")
	Casilla(p, "RR_AuraOpt_SoloGrupo", "Guardar solo a jugadores de mi grupo o banda", -135, "soloGrupo",
		"Si el servidor avisa de los objetos de todo el reino, con esta opción solo se guardan los de tu grupo o banda.")
	Casilla(p, "RR_AuraOpt_Aviso", "Mostrar un mensaje en el chat cada vez que se registre algo", -160, "avisoChat")
	Casilla(p, "RR_AuraOpt_Sonido", "Sonar una alerta cuando el jugador ya tenía el objeto", -185, "sonidoDup")
	Casilla(p, "RR_AuraOpt_AnunciarRef", "Anunciar en la banda la referencia de cada objeto entregado", -210, "anunciarRef",
		"Cuando el servidor avisa «Fulano ha recibido el item... con referencia: N», se escribe en la banda:\n" ..
		"«Entregado: [Objeto] a Fulano - Referencia: N».\n\n" ..
		"Solo lo anuncia una persona: el maestro despojador. Si el botín no es de maestro despojador, el líder.")

	RR_AuraPanelStats = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	RR_AuraPanelStats:SetPoint("TOPLEFT", 22, -245)

	local abrir = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	abrir:SetWidth(160)
	abrir:SetHeight(24)
	abrir:SetPoint("TOPLEFT", 20, -270)
	abrir:SetText("Abrir el registro")
	abrir:SetScript("OnClick", function()
		InterfaceOptionsFrame:Hide()
		if not (RR_AuraLogFrame and RR_AuraLogFrame:IsShown()) then RR_AuraLog_Toggle() end
	end)

	local cmd = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	cmd:SetPoint("TOPLEFT", 22, -305)
	cmd:SetWidth(560)
	cmd:SetJustifyH("LEFT")
	cmd:SetText("También puedes abrirlo con |cFFFFF569/rr registro|r, |cFFFFF569/rrlog|r o con Mayús + clic en el icono de Raid Roll.\n" ..
		"Para pasarlo a un archivo: «Exportar» → «Guardar en archivo» y luego doble clic en Exportar_registro.bat.")

	p:HookScript("OnShow", RR_AuraPanel_UpdateStats)
end

local function CrearPanelCuenta()
	local p = CreateFrame("Frame", "RaidRoll_AuraCuentaPanel", UIParent)
	p.name = "Cuenta atrás"
	p.parent = "Raid Roll"
	InterfaceOptions_AddCategory(p)

	local t = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("Cuenta atrás en pantalla - |cFF69CCF0Comunidad Aura|r")

	local d = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	d:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 0, -8)
	d:SetWidth(560)
	d:SetJustifyH("LEFT")
	d:SetText("Cuando en la banda se avisa «Las tiradas terminan en 10 segundos», aparece en el centro de la pantalla " ..
		"una cuenta grande (10, 9, 8...) y al final el nombre del ganador. Funciona igual si la tirada la maneja otro " ..
		"jugador que tenga este addon.")

	Casilla(p, "RR_AuraOpt_Cuenta", "Mostrar la cuenta atrás grande y el ganador en pantalla", -90, "cuentaPantalla")
	Casilla(p, "RR_AuraOpt_AvisoBanda", "Usar aviso de banda (texto grande para todos) si soy líder o asistente", -115, "avisoBanda",
		"Los avisos de 10 s, 5 s y el ganador salen como aviso de banda, así los ve toda la banda aunque no tenga el addon. " ..
		"Si no eres líder ni asistente, salen en el chat de banda normal.")

	local lbl = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	lbl:SetPoint("TOPLEFT", 22, -160)
	lbl:SetText("Tamaño de la cuenta atrás")

	local s = CreateFrame("Slider", "RR_AuraOpt_Escala", p, "OptionsSliderTemplate")
	s:SetWidth(220)
	s:SetHeight(18)
	s:SetPoint("TOPLEFT", 24, -185)
	s:SetMinMaxValues(50, 200)
	s:SetValueStep(5)
	_G["RR_AuraOpt_EscalaLow"]:SetText("50%")
	_G["RR_AuraOpt_EscalaHigh"]:SetText("200%")
	s:SetScript("OnShow", function(self) self:SetValue(math.floor((DB().cuentaEscala or 1) * 100 + 0.5)) end)
	s:SetScript("OnValueChanged", function(self, v)
		v = v or self:GetValue()
		_G["RR_AuraOpt_EscalaText"]:SetText(math.floor(v + 0.5) .. "%")
		DB().cuentaEscala = v / 100
		if Cuenta then Cuenta:SetScale(v / 100) end
	end)

	local probar = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	probar:SetWidth(170)
	probar:SetHeight(24)
	probar:SetPoint("TOPLEFT", 20, -225)
	probar:SetText("Probar y mover")
	probar:SetScript("OnClick", function()
		InterfaceOptionsFrame:Hide()
		RR_Aura_ProbarCuenta()
	end)

	local reset = CreateFrame("Button", nil, p, "UIPanelButtonTemplate")
	reset:SetWidth(170)
	reset:SetHeight(24)
	reset:SetPoint("LEFT", probar, "RIGHT", 10, 0)
	reset:SetText("Posición por defecto")
	reset:SetScript("OnClick", function()
		DB().cuentaPos = nil
		if Cuenta then PonerPosCuenta() end
	end)

	local nota = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	nota:SetPoint("TOPLEFT", 22, -260)
	nota:SetWidth(560)
	nota:SetJustifyH("LEFT")
	nota:SetText("«Probar y mover» muestra una cuenta de prueba durante 10 segundos: arrástrala con el ratón al lugar " ..
		"que quieras. Clic derecho la cierra. También: |cFFFFF569/rr cuenta|r.")
end

local CAMBIOS = {
	"Todo el addon traducido al español (ventanas, opciones, ayudas, avisos y comandos).",
	"Logo de Comunidad Aura grande y transparente en las ventanas.",
	"«Registro de botín»: guarda los avisos «ha recibido el item ... con referencia» del servidor,",
	"   con fecha, jugador, objeto, referencia, zona y aviso de duplicado (/rr registro).",
	"Registro con buscador, filtro, columnas ajustables y «Guardar en archivo» (.txt / .csv).",
	"Cuenta atrás grande en pantalla (10, 9, 8...) y el ganador; aviso de banda para líderes.",
	"Las ventanas de tiradas, de botín y del registro se pueden estirar.",
	"Al entregar un objeto se anuncia en la banda su número de referencia.",
	"Detección de anuncios de tirada en español y bandas con nombre en español.",
}

local function CrearPanelAcercaDe()
	local p = CreateFrame("Frame", "RaidRoll_AuraAboutPanel", UIParent)
	p.name = "Acerca de"
	p.parent = "Raid Roll"
	InterfaceOptions_AddCategory(p)
	RaidRoll_AuraAboutPanel = p

	local t = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	t:SetPoint("TOPLEFT", 16, -16)
	t:SetText("Acerca de:")

	local logo = p:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(RR_AURA_LOGO)
	logo:SetWidth(360)
	logo:SetHeight(360 / LOGO_RATIO)
	logo:SetPoint("TOP", p, "TOP", 0, -36)

	local cred = p:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	cred:SetPoint("TOP", logo, "BOTTOM", 0, -8)
	cred:SetText(RR_AURA_CREDITO)

	local info = p:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	info:SetPoint("TOP", cred, "BOTTOM", 0, -8)
	info:SetText("Versión Aura " .. RR_AURA_VERSION .. "   ·   Addon original: Raid Roll, de Musou (Killerpet)")

	local tc = p:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	tc:SetPoint("TOPLEFT", p, "TOPLEFT", 24, -290)
	tc:SetText("Información de cambios y desarrollo:")

	local anterior = tc
	for _, linea in ipairs(CAMBIOS) do
		local fs = p:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		fs:SetPoint("TOPLEFT", anterior, "BOTTOMLEFT", 0, -4)
		fs:SetJustifyH("LEFT")
		if string.sub(linea, 1, 3) == "   " then
			fs:SetText("     " .. string.sub(linea, 4))
		else
			fs:SetText("• " .. linea)
		end
		anterior = fs
	end
end

local function AbrirAcercaDe()
	if RaidRoll_AuraAboutPanel then
		InterfaceOptionsFrame_OpenToCategory(RaidRoll_AuraAboutPanel)
		InterfaceOptionsFrame_OpenToCategory(RaidRoll_AuraAboutPanel)
	end
end

----------------------------------------------------------------------
-- Comandos
----------------------------------------------------------------------

-- Lo llama RR_Command. Devuelve true si el comando era nuestro.
function RR_Aura_Command(cmd)
	cmd = Recortar(cmd or "")
	if cmd == "registro" or cmd == "log" or cmd == "botin" or cmd == "botín" then
		RR_AuraLog_Toggle()
		return true
	end
	if cmd == "acerca" or cmd == "acerca de" or cmd == "creditos" or cmd == "créditos" or cmd == "about" then
		AbrirAcercaDe()
		return true
	end
	if cmd == "cuenta" or cmd == "probar cuenta" then
		RR_Aura_ProbarCuenta()
		return true
	end
	if cmd == "ayuda" then
		for i = 1, 13 do RR_Test(RAIDROLL_LOCALE["HELP" .. i]) end
		return true
	end
	return false
end

SLASH_RRAURALOG1 = "/rrlog"
SLASH_RRAURALOG2 = "/botinaura"
SlashCmdList["RRAURALOG"] = function() RR_AuraLog_Toggle() end

----------------------------------------------------------------------
-- Arranque (lo llama RR_SetupVariables cuando se cargan los datos guardados)
----------------------------------------------------------------------

function RR_Aura_Setup()
	if AuraListo then return end
	DB()

	-- logo en la ventana de tiradas y en la de botín
	if RR_RollFrame then RR_Aura_AddLogo(RR_RollFrame, 0.30, 24) end
	if RR_LOOT_FRAME and RaidRoll_LootTrackerLoaded == true then RR_Aura_AddLogo(RR_LOOT_FRAME, 0.30, 24) end

	-- botón "Registro" junto a "Opciones" en la ventana de tiradas
	if RR_BottomFrame and RR_Roll_ExtraOptions then
		RR_Roll_ExtraOptions:ClearAllPoints()
		RR_Roll_ExtraOptions:SetPoint("BottomLeft", RR_BottomFrame, "BottomLeft", 10, 10)
		local b = CreateFrame("Button", "RR_Roll_AuraLogButton", RR_BottomFrame, "UIPanelButtonTemplate")
		b:SetWidth(80)
		b:SetHeight(15)
		b:SetPoint("BottomLeft", RR_BottomFrame, "BottomLeft", 90, 10)
		b:SetText("Registro")
		b:SetScript("OnClick", RR_AuraLog_Toggle)
	end

	-- ventanas que se estiran hacia los lados
	PrepararVentanaTiradas()
	PrepararVentanaBotin()

	-- créditos abajo del panel principal de opciones
	if RaidRoll_Panel and RaidRoll_Panel.panel then
		RR_Aura_AddLogo(RaidRoll_Panel.panel, 0.08, 120)
		local c = RaidRoll_Panel.panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		c:SetPoint("BOTTOMRIGHT", RaidRoll_Panel.panel, "BOTTOMRIGHT", -16, 12)
		c:SetText(RR_AURA_CREDITO .. "  ·  /rr acerca")
	end

	CrearPanelRegistro()
	CrearPanelCuenta()
	CrearPanelAcercaDe()

	AuraListo = true
end
