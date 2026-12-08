--[[
	about.lua
		[Aura] Panel "Acerca de": información de cambios y desarrollo
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local L = LibStub('AceLocale-3.0'):GetLocale('Bagnon-Config')

local About = Bagnon.OptionsPanel:New('BagnonOptions_About', 'Bagnon', L.About, L.AboutTitle)
About:Hide()
Bagnon.AboutOptions = About

local logo = About:CreateTexture(nil, 'ARTWORK')
logo:SetTexture([[Interface\AddOns\Bagnon\textures\AuraLogo]])
logo:SetWidth(256)
logo:SetHeight(256 * 297 / 615)
logo:SetPoint('TOPLEFT', About, 'TOPLEFT', 16, -72)

local credits = About:CreateFontString(nil, 'ARTWORK', 'GameFontNormalLarge')
credits:SetPoint('TOPLEFT', logo, 'BOTTOMLEFT', 0, -12)
credits:SetText(L.AboutCredits)

local version = About:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
version:SetPoint('TOPLEFT', credits, 'BOTTOMLEFT', 0, -8)
version:SetText(L.Version .. ': ' .. (GetAddOnMetadata('Bagnon', 'Version') or '?') .. ' (WowAura)')

local changes = About:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
changes:SetPoint('TOPLEFT', version, 'BOTTOMLEFT', 0, -12)
changes:SetPoint('RIGHT', About, 'RIGHT', -16, 0)
changes:SetJustifyH('LEFT')
changes:SetText(L.AboutChanges)

local original = About:CreateFontString(nil, 'ARTWORK', 'GameFontDisableSmall')
original:SetPoint('TOPLEFT', changes, 'BOTTOMLEFT', 0, -12)
original:SetText(L.AboutOriginal)
