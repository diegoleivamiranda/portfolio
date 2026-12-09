--[[
	Aura.lua
		[Aura] Logo de Comunidad Aura como fondo transparente de las ventanas de
		barras de Skada. El logo siempre se muestra; solo se ajusta la opacidad
		(Interfaz > Accesorios > Skada).
		Adaptado y modificado por Ozmage para WowAura.
--]]

local folder, Skada = ...

local LOGO_TEXTURE = [[Interface\AddOns\Skada\Media\Textures\AuraLogo]]
local LOGO_RATIO = 256 / 512 -- alto / ancho de la textura
local DEFAULT_ALPHA = 0.35
local MIN_ALPHA = 0.15

Skada.AuraLogoTexture = LOGO_TEXTURE
Skada.AuraLogoRatio = LOGO_RATIO

function Skada:AuraGetLogoAlpha()
	local p = self.profile
	local a = p and tonumber(p.auralogoalpha) or DEFAULT_ALPHA
	if a < MIN_ALPHA then a = MIN_ALPHA elseif a > 1 then a = 1 end
	return a
end

function Skada:AuraSetLogoAlpha(value)
	if self.profile then
		self.profile.auralogoalpha = value
	end
	local windows = self.windows
	if not windows then return end
	for i = 1, #windows do
		local win = windows[i]
		if win and win.bargroup then
			self:AuraUpdateLogo(win.bargroup)
		end
	end
end

-- Centra el logo en la zona de las barras (sin contar la barra de título)
function Skada:AuraUpdateLogo(g)
	local logo = g and g.AuraLogo
	if not logo then return end

	local top, bottom = 0, 0
	local backdrop = g.GetBackdrop and g:GetBackdrop()
	if backdrop and backdrop.insets then
		top = backdrop.insets.top or 0
		bottom = backdrop.insets.bottom or 0
	end

	local areaW = (g:GetWidth() or 0) - 8
	local areaH = (g:GetHeight() or 0) - top - bottom - 8
	if areaW <= 10 or areaH <= 10 then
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
	logo:SetPoint("CENTER", g, "CENTER", 0, (bottom - top) / 2)
	logo:SetAlpha(self:AuraGetLogoAlpha())
	logo:Show()
end

-- Crea el logo una sola vez por ventana
function Skada:AuraAttachLogo(g)
	if not g or g.AuraLogo then return end

	-- Capa BORDER: encima del fondo de la ventana y debajo de las barras
	local logo = g:CreateTexture(nil, "BORDER")
	logo:SetTexture(LOGO_TEXTURE)
	g.AuraLogo = logo

	g:HookScript("OnSizeChanged", function(self) Skada:AuraUpdateLogo(self) end)
	g:HookScript("OnShow", function(self) Skada:AuraUpdateLogo(self) end)

	self:AuraUpdateLogo(g)
end
