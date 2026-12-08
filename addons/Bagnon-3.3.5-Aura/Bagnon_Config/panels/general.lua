--[[
	General.lua
		General Bagnon settings
--]]

local Bagnon = LibStub('AceAddon-3.0'):GetAddon('Bagnon')
local L = LibStub('AceLocale-3.0'):GetLocale('Bagnon-Config')

--a hack panel, this is designed to force open to the general options panel when clicked
local BagnonOptions = Bagnon.OptionsPanel:New('Bagnon', nil, 'Bagnon')
BagnonOptions:SetScript('OnShow', function(self)
	InterfaceOptionsFrame_OpenToCategory(Bagnon.GeneralOptions)
	self:Hide()
end)

local GeneralOptions = Bagnon.OptionsPanel:New('BagnonOptions_General', 'Bagnon', L.GeneralSettings, L.GeneralSettingsTitle)
Bagnon.GeneralOptions = GeneralOptions

local SPACING = 6


--[[
	Startup
--]]

function GeneralOptions:Load()
	self:AddWidgets()
	self:UpdateMessages()
end

--[[
	Frame Events
--]]

function GeneralOptions:OnShow()
	self:UpdateMessages()
end

function GeneralOptions:OnHide()
	self:UpdateMessages()
end


--[[
	Messages
--]]

function GeneralOptions:UpdateMessages()
	if not self:IsVisible() then
		self:UnregisterAllMessages()
		return
	end

	self:RegisterMessage('SHOW_EMPTY_ITEM_SLOT_TEXTURE_UPDATE')
	self:RegisterMessage('LOCK_FRAME_POSITIONS_UPDATE')
	self:RegisterMessage('ENABLE_FRAME_UPDATE')
	self:RegisterMessage('BLIZZARD_BAG_PASSTHROUGH_UPDATE')
	self:RegisterMessage('AURA_NORMAL_BAGS_UPDATE')
end

function GeneralOptions:AURA_NORMAL_BAGS_UPDATE(msg, frameID, enable)
	local button = self['normalBags_' .. frameID .. '_Checkbox']
	if button then
		button:UpdateChecked()
	end
end

function GeneralOptions:SHOW_EMPTY_ITEM_SLOT_TEXTURE_UPDATE(msg, enable)
	self:GetEmptyItemSlotTextureCheckbox():UpdateChecked()
end

function GeneralOptions:LOCK_FRAME_POSITIONS_UPDATE(msg, enable)
	self:GetLockFramePositionsCheckbox():UpdateChecked()
end

function GeneralOptions:ENABLE_FRAME_UPDATE(msg, frameID, enable)
	local button = self:GetEnableFrameCheckbox(frameID)
	if button then
		button:UpdateChecked()
	end
end

function GeneralOptions:BLIZZARD_BAG_PASSTHROUGH_UPDATE(msg, enable)
	self:GetBlizzardBagPassThroughCheckbox():UpdateChecked()
end



--[[
	Widgets
--]]

function GeneralOptions:AddWidgets()
	--[Aura] arriba del todo: ver las bolsas con normalidad
	local header = self:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	header:SetPoint('TOPLEFT', self, 'TOPLEFT', 16, -64)
	header:SetText(L.NormalBags)

	local headerDesc = self:CreateFontString(nil, 'ARTWORK', 'GameFontHighlightSmall')
	headerDesc:SetPoint('TOPLEFT', header, 'BOTTOMLEFT', 0, -4)
	headerDesc:SetText(L.NormalBagsDesc)

	local normalInventory = self:CreateNormalBagsCheckbox('inventory')
	normalInventory:SetPoint('TOPLEFT', headerDesc, 'BOTTOMLEFT', -2, -4)

	local normalBank = self:CreateNormalBagsCheckbox('bank')
	normalBank:SetPoint('TOPLEFT', normalInventory, 'BOTTOMLEFT', 0, -SPACING)

	local normalGuildBank = self:CreateNormalBagsCheckbox('guildbank')
	normalGuildBank:SetPoint('TOPLEFT', normalBank, 'BOTTOMLEFT', 0, -SPACING)

	--resto de opciones
	local enableKeyring = self:CreateEnableFrameCheckbox('keys')
	enableKeyring:SetPoint('TOPLEFT', normalGuildBank, 'BOTTOMLEFT', 0, -(SPACING + 10))
	
	local lockFramePositions = self:CreateLockFramePositionsCheckbox()
	lockFramePositions:SetPoint('TOPLEFT', enableKeyring, 'BOTTOMLEFT', 0, -SPACING)
	
	local showEmptyItemSlotTextures = self:CreateEmptyItemSlotTextureCheckbox()
	showEmptyItemSlotTextures:SetPoint('TOPLEFT', lockFramePositions, 'BOTTOMLEFT', 0, -SPACING)
	
	local enableBlizzardBagPassThrough = self:CreateBlizzardBagPassThroughCheckbox()
	enableBlizzardBagPassThrough:SetPoint('TOPLEFT', showEmptyItemSlotTextures, 'BOTTOMLEFT', 0, -SPACING)

	--[Aura] acerca de
	local about = self:CreateFontString(nil, 'ARTWORK', 'GameFontNormal')
	about:SetPoint('BOTTOMLEFT', self, 'BOTTOMLEFT', 16, 34)
	about:SetText(L.About)

	local aboutText = self:CreateFontString(nil, 'ARTWORK', 'GameFontHighlight')
	aboutText:SetPoint('TOPLEFT', about, 'BOTTOMLEFT', 0, -4)
	aboutText:SetText(L.AboutCredits)
end

function GeneralOptions:UpdateWidgets()
	if not self:IsVisible() then
		return
	end

	self:GetEnableFrameCheckbox('inventory'):UpdateChecked()
	self:GetEnableFrameCheckbox('bank'):UpdateChecked()
	self:GetEnableFrameCheckbox('keyring'):UpdateChecked()

	self:GetEmptyItemSlotTextureCheckbox():UpdateChecked()
	self:GetHighlightItemsByQualityCheckbox():UpdateChecked()
	self:GetHighlightQuestItemsCheckbox():UpdateChecked()
	self:GetColorItemSlotsCheckbox():UpdateChecked()
	self:GetBlizzardBagPassThroughCheckbox():UpdateChecked()
end


--[[ Checkboxes ]]--

function GeneralOptions:CreateEnableFrameCheckbox(frameID)
	local button = Bagnon.OptionsCheckButton:New(L['EnableFrame_' .. frameID], self)
	button.frameID = frameID

	button.OnEnableSetting = function(self, enable)
		Bagnon.Settings:SetEnableFrame(self.frameID, enable)
		GeneralOptions:DisplayRequiresRestartPopup()
	end

	button.IsSettingEnabled = function(self)
		return Bagnon.Settings:WillFrameBeEnabled(self.frameID)
	end

	self['enableFrame_' .. frameID .. '_Checkbox'] = button
	return button
end

--[Aura] "Ver las bolsas con normalidad" (inventario, banco o banco de hermandad)
function GeneralOptions:CreateNormalBagsCheckbox(frameID)
	local button = Bagnon.OptionsCheckButton:New(L['NormalBags_' .. frameID], self)
	button.frameID = frameID

	button.OnEnableSetting = function(self, enable)
		GeneralOptions:SetNormalBags(self.frameID, enable)
	end

	button.IsSettingEnabled = function(self)
		return Bagnon.Settings:IsNormalBags(self.frameID)
	end

	self['normalBags_' .. frameID .. '_Checkbox'] = button
	return button
end

function GeneralOptions:SetNormalBags(frameID, enable)
	Bagnon.Settings:SetNormalBags(frameID, enable)

	--el banco de hermandad original, una vez cargado, solo se quita recargando
	if frameID == 'guildbank' and not enable and _G['GuildBankFrame'] then
		self:DisplayReloadPopup()
	end
end

function GeneralOptions:DisplayReloadPopup()
	if not StaticPopupDialogs['BAGNON_AURA_RELOAD'] then
		StaticPopupDialogs['BAGNON_AURA_RELOAD'] = {
			text = L.ReloadNeeded,
			button1 = L.ReloadNow,
			button2 = L.Later,
			OnAccept = function() ReloadUI() end,
			timeout = 0, whileDead = 1, exclusive = 1, hideOnEscape = 1
		}
	end
	StaticPopup_Show('BAGNON_AURA_RELOAD')
end

function GeneralOptions:GetEnableFrameCheckbox(frameID)
	return self['enableFrame_' .. frameID .. '_Checkbox']
end

function GeneralOptions:DisplayRequiresRestartPopup()
	self:CreateRequiresRestartDialog()
	StaticPopup_Show('BAGNON_CONFIRM_REQUIRES_RESTART')
end

function GeneralOptions:CreateRequiresRestartDialog()
	if not StaticPopupDialogs['BAGNON_CONFIRM_REQUIRES_RESTART'] then
		StaticPopupDialogs['BAGNON_CONFIRM_REQUIRES_RESTART'] = {
			text = L.SettingRequiresRestart,
			button1 = OKAY,
			timeout = 0, exclusive = 1, hideOnEscape = 1
		}
	end
end

--show empty item slot textures
function GeneralOptions:CreateEmptyItemSlotTextureCheckbox()
	local button = Bagnon.OptionsCheckButton:New(L.ShowEmptyItemSlotBackground, self)

	button.OnEnableSetting = function(self, enable)
		Bagnon.Settings:SetShowEmptyItemSlotTexture(enable)
	end

	button.IsSettingEnabled = function(self)
		return Bagnon.Settings:ShowingEmptyItemSlotTextures()
	end

	self.showEmptyItemsTextureCheckbox = button
	return button
end

function GeneralOptions:GetEmptyItemSlotTextureCheckbox()
	return self.showEmptyItemsTextureCheckbox
end


--lock frame positions
function GeneralOptions:CreateLockFramePositionsCheckbox()
	local button = Bagnon.OptionsCheckButton:New(L.LockFramePositions, self)

	button.OnEnableSetting = function(self, enable)
		Bagnon.Settings:SetLockFramePositions(enable)
	end

	button.IsSettingEnabled = function(self)
		return Bagnon.Settings:AreFramePositionsLocked()
	end

	self.lockFramePositionsCheckbox = button
	return button
end

function GeneralOptions:GetLockFramePositionsCheckbox()
	return self.lockFramePositionsCheckbox
end


--blizzard bag passthrough
function GeneralOptions:CreateBlizzardBagPassThroughCheckbox()
	local button = Bagnon.OptionsCheckButton:New(L.EnableBlizzardBagPassThrough, self)

	button.OnEnableSetting = function(self, enable)
		Bagnon.Settings:SetEnableBlizzardBagPassThrough(enable)
		GeneralOptions:DisplayRequiresRestartPopup()
	end

	button.IsSettingEnabled = function(self)
		return Bagnon.Settings:WillBlizzardBagPassThroughBeEnabled()
	end

	self.blizzardBagPassThroughCheckbox = button
	return button
end

function GeneralOptions:GetBlizzardBagPassThroughCheckbox()
	return self.blizzardBagPassThroughCheckbox
end 


--[[ Load the thing ]]--

GeneralOptions:Load()