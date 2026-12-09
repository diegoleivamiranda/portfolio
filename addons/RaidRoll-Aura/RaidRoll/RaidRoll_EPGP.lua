--[[
    Raid Roll - Comunidad Aura
    Autor original: Musou (Killerpet)
    Modificación:   Ozmage (Adaptado y modificado por Ozmage para WowAura)
    Fecha:          08/12/2026
    Cambios en este archivo: textos traducidos al español.
    Los cambios de código están marcados con [Aura].
]]



function RR_GetEPGPGuildData()

	if RaidRoll_DB["EPGP"] == nil then RaidRoll_DB["EPGP"] = {} end
-- Setting up default Values
	if RaidRoll_DB["DECAY_P"] == nil then RaidRoll_DB["DECAY_P"]  = 0	end	-- The decay (in %)
	if RaidRoll_DB["EXTRAS_P"] == nil then RaidRoll_DB["EXTRAS_P"] = 0	end	-- Standby EPGP
	if RaidRoll_DB["MIN_EP"] == nil then RaidRoll_DB["MIN_EP"]   = 2500 end		-- Min ep req to be eligable for loot
	if RaidRoll_DB["BASE_GP"] == nil then RaidRoll_DB["BASE_GP"]  = 1	end	-- GP value you start with
	
	
	if RR_EPGPHasLoaded == true then
		RR_ReallyGetEPGPGuildData()
	end
end


function RR_GetEPGPCharacterData(character)

-- setup defaults
local PR = 0
local AboveThreshold = false
local EP = 0
local GP = 0


	if RR_EPGPHasLoaded == true then
		
		PR,AboveThreshold,EP,GP = RR_ReallyGetEPGPCharacterData(character)
		
	end
	
	return PR,AboveThreshold,EP,GP
	
end

function RR_EPGP_Setup()


	if RR_EPGPHasLoaded == true then
		local EPGP_Event = CreateFrame("Frame")
	 
		EPGP_Event:RegisterEvent("CHAT_MSG_RAID")
		EPGP_Event:RegisterEvent("CHAT_MSG_OFFICER")
		EPGP_Event:RegisterEvent("CHAT_MSG_GUILD")
		EPGP_Event:RegisterEvent("CHAT_MSG_ADDON")
		
		EPGP_Event:SetScript("OnEvent", EPGP_Event_Function)
	end
end


function EPGP_Event_Function(self, event, ...)
	local arg1, arg2, arg3, arg4, arg5, arg6 = ...;
	
	if arg1 ~= nil then
		GuildString = string.lower(arg1)
		
		if string.find(GuildString, "epgp") then 
			if RaidRoll_DB["debug"] == true then RR_Test("Texto EPGP encontrado, actualizando hermandad") end
			if IsInGuild() then
				RR_GetEPGPGuildData()
				GuildRoster();
			end
		end
	end
end 