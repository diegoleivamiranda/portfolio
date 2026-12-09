--[[
    Raid Roll - Comunidad Aura
    Autor original: Musou (Killerpet)
    Modificación:   Ozmage (Adaptado y modificado por Ozmage para WowAura)
    Fecha:          08/12/2026
    Cambios en este archivo: textos traducidos al español.
    Los cambios de código están marcados con [Aura].
]]


							function RR_Raid()
							name, ins_type, difficultyIndex, difficultyName, maxPlayers, dynamicDifficulty, isDynamic = GetInstanceInfo()
							
							RR_Test("-----------")
							RR_Test("Nombre: " .. name)
							RR_Test("Tipo: " .. ins_type)
							RR_Test("Dificultad: " .. difficultyIndex)
							RR_Test("Nombre dificultad: " .. difficultyName)
							RR_Test("Jugadores: " .. maxPlayers)
							RR_Test("Dinámica: " .. dynamicDifficulty)
							end














local dataobj = LibStub:GetLibrary("LibDataBroker-1.1"):NewDataObject("Raid Roll", {
	text = "Raid Roll",
	type = "data source",
	icon = "Interface\\Icons\\INV_Helmet_74",
	OnClick = function(clickedframe, button)
		--InterfaceOptionsFrame_OpenToCategory(myconfigframe)
		
		if button == "LeftButton" then
			if IsShiftKeyDown() and RR_AuraLog_Toggle then
				RR_AuraLog_Toggle()
			elseif IsAltKeyDown() then 
				RR_Command("loot")
			else
				RR_Command("toggle")
			end
		elseif button == "RightButton" then
			RR_OptionsScreenToggle()
			
		end
		if RaidRoll_DB["debug"] == true then RR_Test("Clic con " .. button) end
	end,
})

function RR_OptionsScreenToggle()
	if InterfaceOptionsFrame:IsShown() then
		InterfaceOptionsFrame:Hide()
	else
		InterfaceOptionsFrame_OpenToCategory(RaidRoll_Panel.panel);
		RR_GuildRankUpdate()
	end
end



if dataobj ~= nil then

	function dataobj:OnTooltipShow()
		self:AddLine(RAIDROLL_LOCALE["BARTOOLTIP"])
		
		
	end

	function dataobj:OnEnter()
		GameTooltip:SetOwner(self, "ANCHOR_NONE")
		GameTooltip:SetPoint("TOPLEFT", self, "BOTTOMLEFT")
		GameTooltip:ClearLines()
		dataobj.OnTooltipShow(GameTooltip)
		GameTooltip:Show()
	end

	function dataobj:OnLeave()
		GameTooltip:Hide()
	end
	

end
