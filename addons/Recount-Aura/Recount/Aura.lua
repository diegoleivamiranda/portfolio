--[[
	AuraLogo.lua
		[Aura] Logo de Comunidad Aura como fondo transparente de la ventana
		principal de Recount + panel "Acerca de" en Interfaz > Accesorios.
		Adaptado y modificado por Ozmage para WowAura.
--]]

local Recount = _G.Recount
local L = LibStub("AceLocale-3.0"):GetLocale("Recount")

local LOGO_TEXTURE = [[Interface\AddOns\Recount\textures\AuraLogo]]
local LOGO_RATIO = 297 / 615 -- alto / ancho del dibujo del logo
local DEFAULT_ALPHA = 0.35

-- Ajustes guardados en el perfil (con valores por defecto si no existen)
local function GetSettings()
	local profile = Recount.db and Recount.db.profile
	if not profile then
		return { alpha = DEFAULT_ALPHA }
	end
	if type(profile.AuraLogo) ~= "table" then
		profile.AuraLogo = {}
	end
	local s = profile.AuraLogo
	if type(s.alpha) ~= "number" then s.alpha = DEFAULT_ALPHA end
	if s.alpha < 0.15 then s.alpha = 0.15 end
	s.show = nil -- [Aura] ya no se puede ocultar el logo
	return s
end

-- Centra el logo y lo escala para que entre en la zona de las barras
function Recount:UpdateAuraLogo()
	local win = Recount.MainWindow
	local logo = win and win.AuraLogo
	if not logo then return end

	local s = GetSettings() -- el logo siempre se muestra; solo se ajusta la opacidad

	local areaW = (win:GetWidth() or 0) - 12
	local areaH = (win:GetHeight() or 0) - 38
	if areaW <= 0 or areaH <= 0 then
		logo:Hide()
		return
	end

	local w = areaW
	local h = w * LOGO_RATIO
	if h > areaH then
		h = areaH
		w = h / LOGO_RATIO
	end

	logo:SetWidth(w)
	logo:SetHeight(h)
	logo:ClearAllPoints()
	-- centro de la zona útil (debajo del título)
	logo:SetPoint("CENTER", win, "CENTER", 0, -15)
	logo:SetAlpha(s.alpha)
	logo:Show()
end

local function CreateAuraLogo()
	local win = Recount.MainWindow
	if not win or win.AuraLogo then return end

	-- Capa BORDER: por encima del fondo de la ventana y por debajo de las barras
	local logo = win:CreateTexture("Recount_MainWindow_AuraLogo", "BORDER")
	logo:SetTexture(LOGO_TEXTURE)
	win.AuraLogo = logo

	win:HookScript("OnSizeChanged", function() Recount:UpdateAuraLogo() end)
	win:HookScript("OnShow", function() Recount:UpdateAuraLogo() end)

	Recount:UpdateAuraLogo()
end

-- Deslizador de opacidad del logo (se usa en los dos paneles «Acerca de»)
local function CreateAlphaSlider(parent, name, width)
	local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
	slider:SetWidth(width)
	slider:SetMinMaxValues(0.15, 1)
	slider:SetValueStep(0.05)
	_G[name .. "Low"]:SetText("15%")
	_G[name .. "High"]:SetText("100%")
	slider:SetScript("OnValueChanged", function(self, value)
		value = math.floor(value * 100 + 0.5) / 100
		GetSettings().alpha = value
		_G[self:GetName() .. "Text"]:SetText(L["Logo Transparency"] .. ": " .. math.floor(value * 100 + 0.5) .. "%")
		Recount:UpdateAuraLogo()
	end)
	return slider
end

-- Panel "Acerca de" (Interfaz > Accesorios > Recount > Acerca de)
local function CreateAboutPanel()
	local panel = CreateFrame("Frame", "RecountAuraAboutPanel", UIParent)
	panel.name = L["About"]
	panel.parent = "Recount"

	local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", 16, -16)
	title:SetText(L["AboutTitle"])

	local logo = panel:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(LOGO_TEXTURE)
	logo:SetWidth(256)
	logo:SetHeight(256 * LOGO_RATIO)
	logo:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)

	local credits = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
	credits:SetPoint("TOPLEFT", logo, "BOTTOMLEFT", 0, -12)
	credits:SetText(L["AboutCredits"])

	local version = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	version:SetPoint("TOPLEFT", credits, "BOTTOMLEFT", 0, -8)
	version:SetText(L["Version"] .. ": r" .. tostring(Recount.Version or "?") .. " (WowAura)")

	local changes = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	changes:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -12)
	changes:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
	changes:SetJustifyH("LEFT")
	changes:SetText(L["AboutChanges"])

	-- Deslizador: opacidad del logo
	local slider = CreateAlphaSlider(panel, "RecountAuraLogoAlpha", 220)
	slider:SetPoint("TOPLEFT", changes, "BOTTOMLEFT", 4, -34)

	local original = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	original:SetPoint("TOPLEFT", slider, "BOTTOMLEFT", -6, -24)
	original:SetText(L["AboutOriginal"])

	panel:SetScript("OnShow", function()
		local s = GetSettings()
		slider:SetValue(s.alpha)
	end)

	InterfaceOptions_AddCategory(panel)
end

-- Pestaña "Acerca de" dentro de la ventana "Configurar Recount" (GUI_Config.lua)
-- Muestra la misma información que el panel de Interfaz.
function Recount:CreateAuraConfigTab(theFrame)
	-- Fondo opaco para tapar las líneas divisorias de las otras pestañas
	local bg = theFrame:CreateTexture(nil, "BACKGROUND")
	bg:SetPoint("TOPLEFT", theFrame, "TOPLEFT", 2, -34)
	bg:SetPoint("BOTTOMRIGHT", theFrame:GetParent(), "BOTTOMRIGHT", -3, 5)
	bg:SetTexture(24/255, 24/255, 24/255, 1)

	local logo = theFrame:CreateTexture(nil, "ARTWORK")
	logo:SetTexture(LOGO_TEXTURE)
	logo:SetWidth(220)
	logo:SetHeight(220 * LOGO_RATIO)
	logo:SetPoint("TOPLEFT", theFrame, "TOPLEFT", 14, -44)

	local slider = CreateAlphaSlider(theFrame, "RecountAuraConfigLogoAlpha", 190)
	slider:SetPoint("TOP", logo, "BOTTOM", 0, -30)

	local title = theFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", theFrame, "TOPLEFT", 250, -44)
	title:SetText(L["AboutTitle"])

	local credits = theFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	credits:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
	credits:SetText(L["AboutCredits"])

	local version = theFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	version:SetPoint("TOPLEFT", credits, "BOTTOMLEFT", 0, -6)
	version:SetText(L["Version"] .. ": r" .. tostring(Recount.Version or "?") .. " (WowAura)")

	local changes = theFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	changes:SetPoint("TOPLEFT", version, "BOTTOMLEFT", 0, -12)
	changes:SetWidth(335)
	changes:SetJustifyH("LEFT")
	changes:SetText(L["AboutChanges"])

	local original = theFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	original:SetPoint("TOPLEFT", changes, "BOTTOMLEFT", 0, -14)
	original:SetText(L["AboutOriginal"])

	theFrame:SetScript("OnShow", function()
		slider:SetValue(GetSettings().alpha)
	end)
end

-- Se ejecuta justo después de que Recount crea su ventana principal y sus menús
hooksecurefunc(Recount, "OnInitialize", function()
	CreateAuraLogo()
	CreateAboutPanel()
end)

-- Si el perfil cambia, volver a aplicar los ajustes del logo
local profileWatcher = CreateFrame("Frame")
profileWatcher:RegisterEvent("PLAYER_ENTERING_WORLD")
profileWatcher:SetScript("OnEvent", function() Recount:UpdateAuraLogo() end)

-- [Aura] Traducción del panel de perfiles (AceDBOptions) sin tocar la librería
-- compartida: se copian las opciones y solo se cambian los textos de Recount.
local ProfileTexts = {
	default = "Por defecto",
	intro = "Podés cambiar el perfil activo para tener una configuración distinta en cada personaje.",
	reset_desc = "Restablece el perfil actual a sus valores por defecto, por si la configuración se rompió o querés empezar de cero.",
	reset = "Restablecer perfil",
	reset_sub = "Restablece el perfil actual a los valores por defecto",
	choose_desc = "Podés crear un perfil nuevo escribiendo un nombre en el cuadro, o elegir uno de los perfiles existentes.",
	new = "Nuevo",
	new_sub = "Crea un perfil nuevo vacío.",
	choose = "Perfiles existentes",
	choose_sub = "Elegí uno de los perfiles disponibles.",
	copy_desc = "Copia la configuración de un perfil existente al perfil activo.",
	copy = "Copiar de",
	delete_desc = "Borra perfiles existentes que no se usan, para ahorrar espacio y limpiar el archivo SavedVariables.",
	delete = "Borrar un perfil",
	delete_sub = "Borra un perfil de la base de datos.",
	delete_confirm = "¿Seguro que querés borrar el perfil seleccionado?",
	profiles = "Perfiles",
	profiles_sub = "Administrar perfiles",
	current = "Perfil actual:",
}
-- qué texto corresponde a cada opción del panel (clave = nombre de la opción)
local ProfileMap = {
	desc     = { name = "intro" },
	descreset= { name = "reset_desc" },
	reset    = { name = "reset", desc = "reset_sub" },
	choosedesc = { name = "choose_desc" },
	new      = { name = "new", desc = "new_sub" },
	choose   = { name = "choose", desc = "choose_sub" },
	copydesc = { name = "copy_desc" },
	copyfrom = { name = "copy", desc = "copy_desc" },
	deldesc  = { name = "delete_desc" },
	delete   = { name = "delete", desc = "delete_sub", confirmText = "delete_confirm" },
}

function Recount:AuraTranslateProfileOptions(tbl)
	if type(tbl) ~= "table" or type(tbl.args) ~= "table" then return end
	tbl.name = ProfileTexts.profiles
	tbl.desc = ProfileTexts.profiles_sub
	local args = {}
	for key, opt in pairs(tbl.args) do
		local copy = {}
		for k, v in pairs(opt) do copy[k] = v end
		local map = ProfileMap[key]
		if map then
			for field, textKey in pairs(map) do
				copy[field] = ProfileTexts[textKey]
			end
		end
		if key == "desc" then copy.name = copy.name .. "\n" end
		if key == "choosedesc" or key == "copydesc" or key == "deldesc" then copy.name = "\n" .. copy.name end
		if key == "current" then
			copy.name = function(info)
				return ProfileTexts.current .. " " .. NORMAL_FONT_COLOR_CODE .. info.handler:GetCurrentProfile() .. FONT_COLOR_CODE_CLOSE
			end
		end
		args[key] = copy
	end
	tbl.args = args
end
