-- TrinketMenu 12.1.7

TrinketMenu = TrinketMenu or { }
local _, addonTable = ...
local Compat = addonTable.Compat

local _G = _G
local math = math
local tonumber = tonumber
local string = string
local type = type
local pairs = pairs
local ipairs = ipairs
local table = table
local select = select
local format = string.format

local L = TrinketMenu.L

local Masque = LibStub("Masque", true)

local IsClassic = WOW_PROJECT_ID >= WOW_PROJECT_CLASSIC
local IsRetail = WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
local IsForever = WOW_PROJECT_ID == WOW_PROJECT_CAMELOT
local IsModernUI = IsRetail or IsForever

-- Returns itemID, itemType, itemSubType, itemEquipLoc, icon without needing the item to be cached
TrinketMenu.GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant

-- Ids required to support engineering bags
TrinketMenu.BAG = 0 -- 13th return of GetItemInfo on a normal bag
TrinketMenu.ENGINEERING_BAG = 4 -- 13th return of GetItemInfo on an engineering bag
TrinketMenu.TRADE_GOODS = 7 -- 12th return of GetItemInfo on most engineered trinkets
TrinketMenu.DEVICES = 3 -- 13th return of GetItemInfo on most engineered trinkets
TrinketMenu.REQUIRES_ENGINEERING = UNIT_SKINNABLE_BOLTS -- From tooltip when GetItemInfo ambiguous

function TrinketMenu.LoadDefaults()
	TrinketMenuOptions = TrinketMenuOptions or {
		IconPos = -100,					-- Angle of initial minimap icon position
		ShowIcon = "ON",				-- Whether to show the minimap button
		SquareMinimap = "OFF",			-- Whether the minimap is square instead of circular
		CooldownCount = "OFF",			-- Whether to display numerical cooldown counters
		CooldownCountBlizzard = "ON",	-- Whether to display numerical blizzard cooldown counters
		CooldownCountOmniCC = "ON",		-- Whether to display numerical omnicc cooldown counters
		CooldownCountCCC = "ON",		-- Whether to display numerical classiccooldowncount cooldown counters
		LargeCooldown = "ON",			-- Whether cooldown numbers are large or small
		TooltipFollow = "OFF",			-- Whether tooltips follow the mouse
		KeepOpen = "OFF",				-- Whether menu hides after use
		KeepDocked = "ON",				-- Whether to keep menu docked at all times
		Notify = "OFF",					-- Whether a message appears when a trinket is ready
		DisableToggle = "OFF",			-- Whether minimap button toggles trinkets
		NotifyUsedOnly = "OFF",			-- Whether notify happens only on trinkets used
		NotifyChatAlso = "OFF",			-- Whether to send notify to chat also
		Locked = "OFF",					-- Whether windows can be moved/scaled/rotated
		ShowTooltips = "ON",			-- Whether to display tooltips at all
		NotifyThirty = "OFF",			-- Whether to notify cooldowns at 30 seconds instead of 0
		MenuOnShift = "OFF",			-- Whether menu requires Shift to display
		TinyTooltips = "OFF",			-- Whether tooltips display only name and cooldown
		SetColumns = "OFF",				-- Whether number of columns in menu is chosen automatically
		Columns = 4,					-- If SetColumns "ON", number of columns before menu wraps
		ShowHotKeys = "OFF",			-- Whether hotkeys show on trinkets
		StopOnSwap = "OFF",				-- Whether to stop auto queue on all manual swaps
		--RedRange = "OFF",				-- Whether to monitor and red out out of range trinkets
		HidePetBattle = "ON",			-- Whether to hide the trinkets while in a pet battle
		MenuOnRight = "OFF"				-- Whether to open menu with right-click
	}
	TrinketMenuPerOptions = TrinketMenuPerOptions or {
		MainDock = "BOTTOMRIGHT",		-- Corner of main window docked to
		MenuDock = "BOTTOMLEFT",		-- Corner menu window is docked from
		MainOrient = "HORIZONTAL",		-- Direction of main window
		MenuOrient = "VERTICAL",		-- Direction of menu window
		XPos = 400,						-- Left edge of main window
		YPos = 400,						-- Top edge of main window
		MainScale = 1,					-- Scaling of main window
		MenuScale = 1,					-- Scaling of menu window
		OptionsScale = 1,				-- Scaling of options window
		Visible = "ON",					-- Whether to display the trinkets
		FirstUse = true,				-- Whether this is the first time this user has used the mod
		ItemsUsed = { },				-- Table of trinkets used and their cooldown status
		Alpha = 1,						-- Alpha of both windows
		Hidden = { }					-- Table of trinkets hidden
	}
end

-- Misc Variables

TrinketMenu.Version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata)("TrinketMenu", "Version")
BINDING_HEADER_TRINKETMENU = L["BindingHeader"]
_G["BINDING_NAME_CLICK TrinketMenu_Trinket0:LeftButton"] = L["BindingTopTrinket"]
_G["BINDING_NAME_CLICK TrinketMenu_Trinket1:LeftButton"] = L["BindingBottomTrinket"]
_G["BINDING_NAME_Toggle TrinketMenu"] = L["BindingToggle"]

TrinketMenu.MaxTrinkets = 30 -- Add more to TrinketMenu_MenuFrame if this changes
TrinketMenu.BaggedTrinkets = { } -- Indexed by number, 1-30 of trinkets in the menu
TrinketMenu.NumberOfTrinkets = 0 -- Number of trinkets in the menu
TrinketMenu.CombatQueue = { } -- [0] or [1] = item link (or name) of the trinket queued for slot 0 or 1
TrinketMenu.Corners = {"TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT"}

-- Local functions

-- Dock-dependant offset and directions: MainDock..MenuDock
-- Offset (x/yoff): where MenuFrame is positioned relative to MainFrame
-- Direction (x/ydir): the direction trinkets are added to the menu
-- Start (x/ystart): starting offset when building a menu, relativePoint MenuDock
if IsModernUI then
	TrinketMenu.DockStats = {
		["TOPRIGHTTOPLEFT"] =			{ xoff = -7, yoff = 0, xdir = 1, ydir = -1, xstart = 4, ystart = -4 },
		["BOTTOMRIGHTBOTTOMLEFT"] = 	{ xoff = -7, yoff = 0, xdir = 1, ydir = 1, xstart = 4, ystart = 48 },
		["TOPLEFTTOPRIGHT"] =			{ xoff = 7, yoff = 0, xdir = -1, ydir = -1, xstart = -48, ystart = -4 },
		["BOTTOMLEFTBOTTOMRIGHT"] =		{ xoff = 7, yoff = 0, xdir = -1, ydir = 1, xstart = -48, ystart = 48 },
		["TOPRIGHTBOTTOMRIGHT"] =		{ xoff = 0, yoff = -7, xdir = -1, ydir = 1, xstart = -48, ystart = 48 },
		["BOTTOMRIGHTTOPRIGHT"] =		{ xoff = 0, yoff = 7, xdir = -1, ydir = -1, xstart = -48, ystart = -4 },
		["TOPLEFTBOTTOMLEFT"] =			{ xoff = 0, yoff = -7, xdir = 1, ydir = 1, xstart = 4, ystart = 48 },
		["BOTTOMLEFTTOPLEFT"] =			{ xoff = 0, yoff = 7, xdir = 1, ydir = -1, xstart = 4, ystart = -4 }
	}
else
	TrinketMenu.DockStats = {
		["TOPRIGHTTOPLEFT"] =			{ xoff = -12, yoff = 0, xdir = 1, ydir = -1, xstart = 8, ystart = -8 },
		["BOTTOMRIGHTBOTTOMLEFT"] = 	{ xoff = -12, yoff = 0, xdir = 1, ydir = 1, xstart = 8, ystart = 44 },
		["TOPLEFTTOPRIGHT"] =			{ xoff = 12, yoff = 0, xdir = -1, ydir = -1, xstart = -44, ystart = -8 },
		["BOTTOMLEFTBOTTOMRIGHT"] =		{ xoff = 12, yoff = 0, xdir = -1, ydir = 1, xstart = -44, ystart = 44 },
		["TOPRIGHTBOTTOMRIGHT"] =		{ xoff = 0, yoff = -12, xdir = -1, ydir = 1, xstart = -44, ystart = 44 },
		["BOTTOMRIGHTTOPRIGHT"] =		{ xoff = 0, yoff = 12, xdir = -1, ydir = -1, xstart = -44, ystart = -8 },
		["TOPLEFTBOTTOMLEFT"] =			{ xoff = 0, yoff = -12, xdir = 1, ydir = 1, xstart = 8, ystart = 44 },
		["BOTTOMLEFTTOPLEFT"] =			{ xoff = 0, yoff = 12, xdir = 1, ydir = -1, xstart = 8, ystart = -8 }
	}
end

-- Returns offset and direction depending on current docking. ie: TrinketMenu.DockInfo("xoff")
function TrinketMenu.DockInfo(arg1)
	local anchor = TrinketMenuPerOptions.MainDock..TrinketMenuPerOptions.MenuDock
	if TrinketMenu.DockStats[anchor] and arg1 and TrinketMenu.DockStats[anchor][arg1] then
		return TrinketMenu.DockStats[anchor][arg1]
	else
		return 0
	end
end

-- Hide the docking markers
function TrinketMenu.ClearDocking()
	for i = 1, 4 do
		_G["TrinketMenu_MainDock_"..TrinketMenu.Corners[i]]:Hide()
		_G["TrinketMenu_MenuDock_"..TrinketMenu.Corners[i]]:Hide()
	end
end

-- Returns true if the two values are close to each other
function TrinketMenu.Near(arg1, arg2)
	return (math.max(arg1, arg2) - math.min(arg1, arg2)) < 15
end

-- Moves the MenuFrame to the dock position against MainFrame
function TrinketMenu.DockWindows()
	TrinketMenu.ClearDocking()
	if TrinketMenuOptions.KeepDocked == "ON" then
		TrinketMenu_MenuFrame:ClearAllPoints()
		TrinketMenu_MenuFrame:SetPoint(TrinketMenuPerOptions.MenuDock, "TrinketMenu_MainFrame", TrinketMenuPerOptions.MainDock, TrinketMenu.DockInfo("xoff"), TrinketMenu.DockInfo("yoff"))
	end
	if TrinketMenu_MenuFrame:IsVisible() then
		TrinketMenu.BuildMenu()
	end
end

-- Displays windows vertically or horizontally
function TrinketMenu.OrientWindows()
	if TrinketMenuPerOptions.MainOrient == "HORIZONTAL" then
		if IsModernUI then
			TrinketMenu_MainFrame:SetWidth(97)
			TrinketMenu_MainFrame:SetHeight(52)
		else
			TrinketMenu_MainFrame:SetWidth(92)
			TrinketMenu_MainFrame:SetHeight(52)
		end
	else
		if IsModernUI then
			TrinketMenu_MainFrame:SetWidth(52)
			TrinketMenu_MainFrame:SetHeight(97)
		else
			TrinketMenu_MainFrame:SetWidth(52)
			TrinketMenu_MainFrame:SetHeight(92)
		end
	end
end

function TrinketMenu.ScaleFrame(scale)
	TrinketMenu.FrameToScale:SetScale(scale)
end

if C_Container then
	function TrinketMenu.GetContainerNumSlots(bagID)
		return C_Container.GetContainerNumSlots(bagID)
	end
	function TrinketMenu.GetContainerItemCooldown(bagID, slotIndex)
		return C_Container.GetContainerItemCooldown(bagID, slotIndex)
	end
	function TrinketMenu.GetContainerItemInfo(bagID, slotIndex)
		return C_Container.GetContainerItemInfo(bagID, slotIndex)
	end
	function TrinketMenu.GetContainerItemLink(bagID, slotIndex)
		return C_Container.GetContainerItemLink(bagID, slotIndex)
	end
	function TrinketMenu.PickupContainerItem(bagID, slotIndex)
		return C_Container.PickupContainerItem(bagID, slotIndex)
	end
	function TrinketMenu.GetItemCooldown(itemID)
		return C_Container.GetItemCooldown(itemID)
	end
	function TrinketMenu.ContainerIDToInventoryID(bagID)
		return C_Container.ContainerIDToInventoryID(bagID)
	end
else
	function TrinketMenu.GetContainerNumSlots(bagID)
		return _G.GetContainerNumSlots(bagID)
	end
	function TrinketMenu.GetContainerItemCooldown(bagID, slotIndex)
		return _G.GetContainerItemCooldown(bagID, slotIndex)
	end
	function TrinketMenu.GetContainerItemInfo(bagID, slotIndex)
		local texture, itemCount, locked, quality, readable, lootable, itemLink, isFiltered, noValue, itemID, isBound = _G.GetContainerItemInfo(bagID, slotIndex)
		if texture then
			return {
				iconFileID = texture,
				stackCount = itemCount,
				isLocked = locked,
				quality = quality,
				isReadable = readable,
				hasLoot = lootable,
				hyperlink = itemLink,
				isFiltered = isFiltered,
				hasNoValue = noValue,
				itemID = itemID,
				isBound = isBound,
			}
		end
	end
	function TrinketMenu.GetContainerItemLink(bagID, slotIndex)
		return _G.GetContainerItemLink(bagID, slotIndex)
	end
	function TrinketMenu.PickupContainerItem(bagID, slotIndex)
		return _G.PickupContainerItem(bagID, slotIndex)
	end
	function TrinketMenu.GetItemCooldown(itemID)
		return _G.GetItemCooldown(itemID)
	end
	function TrinketMenu.ContainerIDToInventoryID(bagID)
		return _G.ContainerIDToInventoryID(bagID)
	end
end

-- Scan inventory and build MenuFrame
function TrinketMenu.BuildMenu()
	if not IsShiftKeyDown() and TrinketMenuOptions.MenuOnShift == "ON" then
		return
	end
	local trinketIndex = 1
	local _, itemLink, itemID, itemName, equipSlot, itemTexture
	-- Go through bags and gather trinkets into .BaggedTrinkets
	for i = 0, 4 do
		for j = 1, TrinketMenu.GetContainerNumSlots(i) do
			itemLink = TrinketMenu.GetContainerItemLink(i, j)
			if itemLink then
				_, _, itemID, itemName = string.find(itemLink, "item:(%d+).+%[(.+)%]")
				_, _, _, equipSlot, itemTexture = TrinketMenu.GetItemInfoInstant(itemID or itemLink)
				if equipSlot == "INVTYPE_TRINKET" and (IsAltKeyDown() or not TrinketMenuPerOptions.Hidden[itemID]) then
					if not TrinketMenu.BaggedTrinkets[trinketIndex] then
						TrinketMenu.BaggedTrinkets[trinketIndex] = { }
					end
					TrinketMenu.BaggedTrinkets[trinketIndex].id = itemID
					TrinketMenu.BaggedTrinkets[trinketIndex].bag = i
					TrinketMenu.BaggedTrinkets[trinketIndex].slot = j
					TrinketMenu.BaggedTrinkets[trinketIndex].name = itemName
					TrinketMenu.BaggedTrinkets[trinketIndex].texture = itemTexture
					trinketIndex = trinketIndex + 1
				end
			end
		end
	end
	TrinketMenu.NumberOfTrinkets = math.min(trinketIndex - 1, TrinketMenu.MaxTrinkets)
	if TrinketMenu.NumberOfTrinkets < 1 then
		-- User has no bagged trinkets :(
		TrinketMenu_MenuFrame:Hide()
	else
		-- Display trinkets outward from docking point
		local col, row, xpos, ypos = 0, 0, TrinketMenu.DockInfo("xstart"), TrinketMenu.DockInfo("ystart")
		local max_cols = 1
		if TrinketMenu.NumberOfTrinkets > 24 then
			max_cols = 5
		elseif TrinketMenu.NumberOfTrinkets > 18 then
			max_cols = 4
		elseif TrinketMenu.NumberOfTrinkets > 12 then
			max_cols = 3
		elseif TrinketMenu.NumberOfTrinkets > 4 then
			max_cols = 2
		end
		if TrinketMenuOptions.SetColumns == "ON" and TrinketMenuOptions.Columns then
			max_cols = TrinketMenuOptions.Columns
		end
		local item, icon
		for i = 1, TrinketMenu.NumberOfTrinkets do
			item = _G["TrinketMenu_Menu"..i]
			icon = _G["TrinketMenu_Menu"..i.."Icon"]
			icon:SetTexture(TrinketMenu.BaggedTrinkets[i].texture)
			if TrinketMenuPerOptions.Hidden[TrinketMenu.BaggedTrinkets[i].id] then
				icon:SetDesaturated(true)
			else
				icon:SetDesaturated(false)
			end
			item:SetPoint("TOPLEFT", "TrinketMenu_MenuFrame", TrinketMenuPerOptions.MenuDock, xpos, ypos)
			if TrinketMenuPerOptions.MenuOrient == "VERTICAL" then
				xpos = xpos + TrinketMenu.DockInfo("xdir") * (IsModernUI and 45 or 40)
				col = col + 1
				if col == max_cols then
					xpos = TrinketMenu.DockInfo("xstart")
					col = 0
					ypos = ypos + TrinketMenu.DockInfo("ydir") * (IsModernUI and 45 or 40)
					row = row + 1
				end
				item:Show()
			else
				ypos = ypos + TrinketMenu.DockInfo("ydir") * (IsModernUI and 45 or 40)
				col = col + 1
				if col == max_cols then
					ypos = TrinketMenu.DockInfo("ystart")
					col = 0
					xpos = xpos + TrinketMenu.DockInfo("xdir") * (IsModernUI and 45 or 40)
					row = row + 1
				end
				item:Show()
			end
		end
		for i = (TrinketMenu.NumberOfTrinkets + 1), TrinketMenu.MaxTrinkets do
			_G["TrinketMenu_Menu"..i]:Hide()
		end
		if col == 0 then
			row = row - 1
		end
		if TrinketMenuPerOptions.MenuOrient == "VERTICAL" then
			TrinketMenu_MenuFrame:SetWidth((IsModernUI and 7 or 12) + (max_cols * (IsModernUI and 45 or 40)))
			TrinketMenu_MenuFrame:SetHeight((IsModernUI and 7 or 12) + ((row + 1) * (IsModernUI and 45 or 40)))
		else
			TrinketMenu_MenuFrame:SetWidth((IsModernUI and 7 or 12) + ((row + 1) * (IsModernUI and 45 or 40)))
			TrinketMenu_MenuFrame:SetHeight((IsModernUI and 7 or 12) + (max_cols * (IsModernUI and 45 or 40)))
		end
		TrinketMenu.UpdateMenuCooldowns()
		TrinketMenu_MenuFrame:Show()
		TrinketMenu.StartTimer("MenuMouseover")
	end
end

function TrinketMenu.Initialize()
	if TrinketMenu.Initialized then
		return
	end
	local options = TrinketMenuOptions
	-- Set skin
	if (Masque and not TrinketMenu.MasqueGroup) then
		local group = Masque:Group("TrinketMenu")
		TrinketMenu.MasqueGroup = group
		group:AddButton(TrinketMenu_Trinket0)
		group:AddButton(TrinketMenu_Trinket1)
		for i = 1, 30 do
			_G["TrinketMenu_Menu"..i]:SetFrameLevel(2)
			group:AddButton(_G["TrinketMenu_Menu"..i])
		end
	end
	options.KeepDocked = options.KeepDocked or "ON" -- New option for 2.1
	options.Notify = options.Notify or "OFF" -- 2.1
	options.DisableToggle = options.DisableToggle or "OFF" -- New option for 2.2
	options.NotifyUsedOnly = options.NotifyUsedOnly or "OFF" -- 2.2
	options.NotifyChatAlso = options.NotifyChatAlso or "OFF" -- 2.2
	options.ShowTooltips = options.ShowTooltips or "ON" -- 2.3
	options.NotifyThirty = options.NotifyThirty or "OFF" -- 2.5
	options.SquareMinimap = options.SquareMinimap or "OFF" -- 2.6
	options.MenuOnShift = options.MenuOnShift or "OFF" -- 2.6
	options.TinyTooltips = options.TinyTooltips or "OFF" -- 3.0
	options.SetColumns = options.SetColumns or "OFF" -- 3.0
	options.Columns = options.Columns or 4 -- 3.0
	options.CooldownCount = options.CooldownCount or "OFF" -- 3.0
	options.LargeCooldown = options.LargeCooldown or "OFF" -- 3.0
	options.ShowHotKeys = options.ShowHotKeys or "OFF" -- 3.0
	TrinketMenuPerOptions.ItemsUsed = TrinketMenuPerOptions.ItemsUsed or { } -- 3.0
	options.StopOnSwap = options.StopOnSwap or "OFF" -- 3.2
	options.HideOnLoad = options.HideOnLoad or "OFF" -- 3.4
	--options.RedRange = options.RedRange or "OFF" -- 3.54
	options.HidePetBattle = options.HidePetBattle or "ON" -- 6.0.3
	options.CooldownCountBlizzard = options.CooldownCountBlizzard or "ON" -- 11.1.6
	options.CooldownCountOmniCC = options.CooldownCountOmniCC or "ON" -- 11.1.6
	options.CooldownCountCCC = options.CooldownCountCCC or "ON" -- 12.1.7
	TrinketMenuPerOptions.Alpha = TrinketMenuPerOptions.Alpha or 1 -- 3.5
	TrinketMenuPerOptions.OptionsScale = TrinketMenuPerOptions.OptionsScale or 1 -- 12.1.7
	TrinketMenuPerOptions.Hidden = TrinketMenuPerOptions.Hidden or { }
	options.MenuOnRight = options.MenuOnRight or "OFF" -- 3.61
	if TrinketMenuPerOptions.XPos and TrinketMenuPerOptions.YPos then
		TrinketMenu_MainFrame:ClearAllPoints()
		TrinketMenu_MainFrame:SetPoint("TOPLEFT", "UIParent", "BOTTOMLEFT", TrinketMenuPerOptions.XPos, TrinketMenuPerOptions.YPos)
	end
	if TrinketMenuPerOptions.MainScale then
		TrinketMenu_MainFrame:SetScale(TrinketMenuPerOptions.MainScale)
	end
	if TrinketMenuPerOptions.MenuScale then
		TrinketMenu_MenuFrame:SetScale(TrinketMenuPerOptions.MenuScale)
	end
	TrinketMenu.ReflectAlpha()
	TrinketMenu_Trinket0:SetAttribute("type", "macro")
	TrinketMenu_Trinket1:SetAttribute("type", "macro")
	-- Use a macro instead of the "item" action: its slot-only path calls C_Item.IsEquippableItem(nil), which errors on newer clients
	TrinketMenu_Trinket0:SetAttribute("macrotext", "/use 13")
	TrinketMenu_Trinket1:SetAttribute("macrotext", "/use 14")
	if TrinketMenu.QueueInit then
		-- Alt has a special purpose if queue installed
		TrinketMenu_Trinket0:SetAttribute("alt-macrotext*", ATTRIBUTE_NOOP)
		TrinketMenu_Trinket1:SetAttribute("alt-macrotext*", ATTRIBUTE_NOOP)
	end
	TrinketMenu_Trinket0:SetAttribute("shift-macrotext*", ATTRIBUTE_NOOP)
	TrinketMenu_Trinket1:SetAttribute("shift-macrotext*", ATTRIBUTE_NOOP)
	TrinketMenu.ReflectMenuOnRight()
	TrinketMenu.InitTimers()
	TrinketMenu.CreateTimer("UpdateWornTrinkets", TrinketMenu.UpdateWornTrinkets, .75)
	TrinketMenu.CreateTimer("DockingMenu", TrinketMenu.DockingMenu, .2, 1)
	TrinketMenu.CreateTimer("MenuMouseover", TrinketMenu.MenuMouseover, .25, 1)
	TrinketMenu.CreateTimer("TooltipUpdate", TrinketMenu.TooltipUpdate, 1, 1)
	TrinketMenu.CreateTimer("CooldownUpdate", TrinketMenu.CooldownUpdate, 1, 1)
	TrinketMenu.CreateTimer("QueueUpdate", TrinketMenu.QueueUpdate, 1, 1)
	--TrinketMenu.CreateTimer("RedRange", TrinketMenu.RedRangeUpdate, .33, 1)
	hooksecurefunc("UseInventoryItem", TrinketMenu.UseInventoryItem)
	hooksecurefunc("UseAction", TrinketMenu.UseAction)
	TrinketMenu.InitOptions()
	TrinketMenu.UpdateWornTrinkets()
	TrinketMenu.DockWindows()
	TrinketMenu.OrientWindows()
	if options.CooldownCount == "ON" or options.NotifyThirty == "ON" or options.Notify == "ON" then
		TrinketMenu.StartTimer("CooldownUpdate")
	end
	TrinketMenu.ReflectCooldownCounts()
	TrinketMenu.QueueUpdate()
	--TrinketMenu.StartTimer("QueueUpdate")
	--TrinketMenu.ReflectRedRange()
	if TrinketMenuPerOptions.Visible == "ON" and (GetInventoryItemLink("player", 13) or GetInventoryItemLink("player", 14)) then
		TrinketMenu_MainFrame:Show()
	end
	-- Fix for OmniCC
	TrinketMenu_MainFrame:SetFrameLevel(1)
	TrinketMenu_MenuFrame:SetFrameLevel(1)
	TrinketMenu_Trinket0:SetFrameLevel(2)
	TrinketMenu_Trinket1:SetFrameLevel(2)
	for i = 1, TrinketMenu.MaxTrinkets do
		_G["TrinketMenu_Menu"..i]:SetFrameLevel(2)
	end
	TrinketMenu.Initialized = true
end

function TrinketMenu.ReflectMenuOnRight()
	if InCombatLockdown() then
		return
	end
	TrinketMenu_Trinket0:SetAttribute("macrotext2", TrinketMenuOptions.MenuOnRight == "ON" and ATTRIBUTE_NOOP or nil)
	TrinketMenu_Trinket1:SetAttribute("macrotext2", TrinketMenuOptions.MenuOnRight == "ON" and ATTRIBUTE_NOOP or nil)
end

-- Returns true if the player is really dead or ghost, not merely FD
function TrinketMenu.IsPlayerReallyDead()
	-- On clients where UnitIsDeadOrGhost is true while feigning (Vanilla era), UnitIsFeignDeath tells them apart
	return UnitIsDeadOrGhost("player") and not (UnitIsFeignDeath and UnitIsFeignDeath("player"))
end

function TrinketMenu.ItemInfo(slot)
	local link = GetInventoryItemLink("player", slot)
	local name, equipLoc, texture
	if link then
		local _, _, id = string.find(link, "item:(%d+)")
		name, _, _, _, _, _, _, _, equipLoc = C_Item.GetItemInfo(id)
		-- GetItemInfo returns nil until the item is cached (common right after login), the inventory texture is always available
		texture = GetInventoryItemTexture("player", slot)
	else
		_, texture = GetInventorySlotInfo("Trinket"..(slot - 13).."Slot")
	end
	return texture, name, equipLoc
end

local GetDetailedItemLevelInfo = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo

-- Returns inventory slot or nil, bag, slot of an item given by link, name or id
-- A link finds that exact copy, a name or id finds the highest item level copy in the bags
function TrinketMenu.FindItem(item, includeInventory)
	if type(item) == "string" and string.find(item, "|Hitem:") then
		if includeInventory then
			for i = 13, 14 do
				if GetInventoryItemLink("player", i) == item then
					return i
				end
			end
		end
		for i = 0, 4 do
			for j = 1, TrinketMenu.GetContainerNumSlots(i) do
				if TrinketMenu.GetContainerItemLink(i, j) == item then
					return nil, i, j
				end
			end
		end
		-- The exact copy is gone or its link changed, fall back to any copy of the same item
		item = strmatch(item, "item:(%d+)")
		if not item then
			return
		end
	end
	item = tostring(item)
	local byID = string.find(item, "^%d+$") ~= nil
	if includeInventory then
		for i = 13, 14 do
			local itemLink = GetInventoryItemLink("player", i)
			if itemLink and (item == strmatch(itemLink, "item:(%d+)") or (not byID and item == C_Item.GetItemInfo(itemLink))) then
				return i
			end
		end
	end
	local bestBag, bestSlot, bestLevel
	for i = 0, 4 do
		for j = 1, TrinketMenu.GetContainerNumSlots(i) do
			local containerItemLink = TrinketMenu.GetContainerItemLink(i, j)
			if containerItemLink and (item == strmatch(containerItemLink, "item:(%d+)") or (not byID and item == C_Item.GetItemInfo(containerItemLink))) then
				local level = GetDetailedItemLevelInfo and GetDetailedItemLevelInfo(containerItemLink) or 0
				if not bestLevel or level > bestLevel then
					bestBag, bestSlot, bestLevel = i, j, level
				end
			end
		end
	end
	if bestBag then
		return nil, bestBag, bestSlot
	end
end

-- Frame Scripts

function TrinketMenu.OnLoad(self)
	self:OnBackdropLoaded()
	self:SetBackdropColor(0.0, 0.0, 0.0)
	self:SetBackdropBorderColor(0.0, 0.0, 0.0)
	SlashCmdList["TrinketMenuCOMMAND"] = TrinketMenu.SlashHandler
	SLASH_TrinketMenuCOMMAND1 = "/trinketmenu"
	SLASH_TrinketMenuCOMMAND2 = "/trinket"
	self:RegisterEvent("ADDON_LOADED")
	self:RegisterEvent("PLAYER_LOGIN")
	self:RegisterEvent("PLAYER_ENTERING_WORLD")
end

function TrinketMenu.OnEvent(self, event, ...)
	if event == "PLAYER_REGEN_ENABLED" and not TrinketMenu.Initialized then
		-- Setup was deferred because of combat lockdown
		TrinketMenu.Initialize()
	end
	if event == "UNIT_INVENTORY_CHANGED" then
		local unitID = ...
		if unitID == "player" then
			TrinketMenu.UpdateWornTrinkets()
		end
	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		TrinketMenu.UpdateWornTrinkets()
	elseif event == "ACTIONBAR_UPDATE_COOLDOWN" then
		TrinketMenu.UpdateWornCooldowns(1)
	elseif event == "PET_BATTLE_OPENING_START" then
		if TrinketMenuOptions.HidePetBattle == "ON" then
			-- Record the menu first, hiding MainFrame also hides the menu
			TrinketMenu_MenuFrame.WasShown = TrinketMenu_MenuFrame:IsShown()
			TrinketMenu_MainFrame.WasShown = TrinketMenu_MainFrame:IsShown()
			if TrinketMenu_MainFrame.WasShown then
				TrinketMenu.PetBattleHide = true
				TrinketMenu_MainFrame:Hide()
				TrinketMenu.PetBattleHide = nil
			end
			TrinketMenu_MenuFrame:Hide()
		end
	elseif event == "PET_BATTLE_CLOSE" then
		if TrinketMenuOptions.HidePetBattle == "ON" then
			if TrinketMenu_MainFrame.WasShown then
				TrinketMenu_MainFrame:Show()
			end
			if TrinketMenu_MenuFrame.WasShown then
				TrinketMenu_MenuFrame:Show()
			end
			TrinketMenu_MainFrame.WasShown = nil
			TrinketMenu_MenuFrame.WasShown = nil
		end
	elseif (event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_UNGHOST" or event == "PLAYER_ALIVE") and not TrinketMenu.IsPlayerReallyDead() then
		if TrinketMenu.CombatQueue[0] or TrinketMenu.CombatQueue[1] then
			TrinketMenu.EquipTrinketByName(TrinketMenu.CombatQueue[0], 13)
			TrinketMenu.EquipTrinketByName(TrinketMenu.CombatQueue[1], 14)
			TrinketMenu.CombatQueue[0] = nil
			TrinketMenu.CombatQueue[1] = nil
			TrinketMenu.UpdateCombatQueue()
		end
		TrinketMenu_OptMenuOnRight:Enable()
	elseif event == "UPDATE_BINDINGS" then
		TrinketMenu.KeyBindingsChanged()
	elseif event == "PLAYER_REGEN_DISABLED" then
		TrinketMenu_OptMenuOnRight:Disable()
	elseif event == "ADDON_LOADED" then
		local addonName = ...
		if addonName == "TrinketMenu" then
			TrinketMenu.LoadDefaults()
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		-- Secure attributes can't be set in combat (/reload while fighting), PLAYER_REGEN_ENABLED finishes setup
		if not InCombatLockdown() then
			TrinketMenu.Initialize()
		end
	elseif event == "PLAYER_LOGIN" then
		self:RegisterEvent("PLAYER_REGEN_ENABLED")
		self:RegisterEvent("PLAYER_REGEN_DISABLED")
		self:RegisterEvent("PLAYER_UNGHOST")
		self:RegisterEvent("PLAYER_ALIVE")
		self:RegisterEvent("UNIT_INVENTORY_CHANGED")
		self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
		self:RegisterEvent("UPDATE_BINDINGS")
		self:RegisterEvent("ACTIONBAR_UPDATE_COOLDOWN")
		if not (IsClassic or IsForever) then
			self:RegisterEvent("PET_BATTLE_OPENING_START")
			self:RegisterEvent("PET_BATTLE_CLOSE")
		end
	end
end

function TrinketMenu.UpdateWornTrinkets()
	local texture, name = TrinketMenu.ItemInfo(13)
	TrinketMenu_Trinket0Icon:SetTexture(texture)
	texture, name = TrinketMenu.ItemInfo(14)
	TrinketMenu_Trinket1Icon:SetTexture(texture)
	TrinketMenu_Trinket0Icon:SetDesaturated(false)
	TrinketMenu_Trinket0:SetChecked(false)
	TrinketMenu_Trinket1Icon:SetDesaturated(false)
	TrinketMenu_Trinket1:SetChecked(false)
	TrinketMenu.UpdateWornCooldowns()
	if TrinketMenu_MenuFrame:IsVisible() then
		TrinketMenu.BuildMenu()
	end
	-- Show the window once trinkets are available if it was skipped at login (no trinket data yet)
	local inPetBattle = C_PetBattles and C_PetBattles.IsInBattle()
	if TrinketMenu.Initialized and TrinketMenuPerOptions.Visible == "ON" and not TrinketMenu_MainFrame:IsShown() and not InCombatLockdown() and not inPetBattle and (GetInventoryItemLink("player", 13) or GetInventoryItemLink("player", 14)) then
		TrinketMenu_MainFrame:Show()
	end
end

function TrinketMenu.SlashHandler(msg)
	local _, _, which, profile = string.find(msg, "load (%S+) (.+)")
	if profile and TrinketMenu.SetQueue then
		which = string.lower(which)
		if which == "top" or which == "0" then
			which = 0
		elseif which == "bottom" or which == "1" then
			which = 1
		end
		if type(which) == "number" then
			TrinketMenu.SetQueue(which, "SORT", profile)
			return
		end
	end
	msg = string.lower(msg)
	if not msg or msg == "" then
		TrinketMenu.ToggleFrame(TrinketMenu_MainFrame)
	elseif string.find(msg, "^opt") or string.find(msg, "^config") then
		TrinketMenu.ToggleFrame(TrinketMenu_OptFrame)
	elseif msg == "lock" then
		TrinketMenuOptions.Locked = "ON"
		TrinketMenu.DockWindows()
		TrinketMenu.ReflectLock()
	elseif msg == "unlock" then
		TrinketMenuOptions.Locked = "OFF"
		TrinketMenu.DockWindows()
		TrinketMenu.ReflectLock()
	elseif msg == "reset" then
		TrinketMenu.ResetSettings()
	elseif msg == "resetpos" then
		TrinketMenu.ResetPosition()
	elseif msg == "clear" then
		wipe(TrinketMenuPerOptions.Hidden)
		DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu: "..L["Slash_Cleared"])
	elseif string.find(msg, "alpha") then
		local _, _, alpha = string.find(msg, "alpha (.+)")
		alpha = tonumber(alpha)
		if alpha and alpha > 0 and alpha <= 1.0 then
			TrinketMenuPerOptions.Alpha = alpha
		else
			DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu alpha:")
			DEFAULT_CHAT_FRAME:AddMessage("/trinket alpha (number) : "..L["Slash_Alpha"])
		end
		TrinketMenu.ReflectAlpha()
	elseif string.find(msg, "scale") then
		local _, _, menuscale = string.find(msg, "scale menu (.+)")
		if tonumber(menuscale) then
			TrinketMenu.FrameToScale = TrinketMenu_MenuFrame
			TrinketMenu.ScaleFrame(tonumber(menuscale))
		end
		local _, _, mainscale = string.find(msg, "scale main (.+)")
		if tonumber(mainscale) then
			TrinketMenu.FrameToScale = TrinketMenu_MainFrame
			TrinketMenu.ScaleFrame(tonumber(mainscale))
		end
		if not tonumber(menuscale) and not tonumber(mainscale) then
			DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu scale:")
			DEFAULT_CHAT_FRAME:AddMessage("/trinket scale main (number) : "..L["Slash_ScaleMain"])
			DEFAULT_CHAT_FRAME:AddMessage("/trinket scale menu (number) : "..L["Slash_ScaleMenu"])
			DEFAULT_CHAT_FRAME:AddMessage(L["Slash_Example"].." /trinket scale menu 0.85")
			DEFAULT_CHAT_FRAME:AddMessage(L["Slash_ScaleNote"])
		end
		TrinketMenu.FrameToScale = nil
		TrinketMenuPerOptions.MainScale = TrinketMenu_MainFrame:GetScale()
		TrinketMenuPerOptions.MenuScale = TrinketMenu_MenuFrame:GetScale()
		TrinketMenu_OptMainScaleSlider:SetValue(TrinketMenuPerOptions.MainScale)
		TrinketMenu_OptMenuScaleSlider:SetValue(TrinketMenuPerOptions.MenuScale)
	elseif string.find(msg, "load") then
		DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu load:")
		DEFAULT_CHAT_FRAME:AddMessage("/trinket load (top|bottom) "..L["Slash_ProfileName"].."\n"..L["Slash_Example"].." /trinket load bottom PvP")
	else
		DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu "..L["Slash_Usage"]..":")
		DEFAULT_CHAT_FRAME:AddMessage("/trinket, /trinketmenu : "..L["Slash_Toggle"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket reset : "..L["Slash_Reset"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket resetpos : "..L["Slash_ResetPos"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket clear : "..L["Slash_Clear"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket opt : "..L["Slash_Opt"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket lock|unlock : "..L["Slash_Lock"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket scale main|menu (number) : "..L["Slash_Scale"])
		DEFAULT_CHAT_FRAME:AddMessage("/trinket load top|bottom "..L["Slash_ProfileName"].." : "..L["Slash_Load"])
	end
end

function TrinketMenu.ResetSettings()
	StaticPopupDialogs["TRINKETMENURESET"] = {
		text = L["ResetConfirm"],
		button1 = L["ResetYes"], button2 = L["ResetNo"], showAlert = 1, timeout = 0, whileDead = 1,
		OnAccept = function()
			TrinketMenuOptions = nil
			TrinketMenuPerOptions = nil
			TrinketMenuQueue = nil
			ReloadUI()
		end
	}
	StaticPopup_Show("TRINKETMENURESET")
end

-- Moves the main window to the middle of the screen and saves that position
function TrinketMenu.ResetPosition()
	-- The main window holds secure buttons, it can't be moved in combat
	if InCombatLockdown() then
		DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu: "..L["Slash_ResetPosCombat"])
		return
	end
	local frame = TrinketMenu_MainFrame
	frame:ClearAllPoints()
	frame:SetPoint("CENTER", UIParent, "CENTER")
	-- Store it the same way dragging does, as the top left corner
	TrinketMenuPerOptions.XPos = frame:GetLeft()
	TrinketMenuPerOptions.YPos = frame:GetTop()
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", TrinketMenuPerOptions.XPos, TrinketMenuPerOptions.YPos)
	TrinketMenu.DockWindows()
	DEFAULT_CHAT_FRAME:AddMessage("|cFFFFFF00TrinketMenu: "..L["Slash_ResetPosDone"])
end

-- Window Movement

function TrinketMenu.MainFrame_OnMouseUp(self, button)
	if InCombatLockdown() then
		return
	end
	if button == "LeftButton" then
		self:StopMovingOrSizing()
		TrinketMenuPerOptions.XPos = TrinketMenu_MainFrame:GetLeft()
		TrinketMenuPerOptions.YPos = TrinketMenu_MainFrame:GetTop()
	elseif TrinketMenuOptions.Locked == "OFF" then
		if TrinketMenuPerOptions.MainOrient == "VERTICAL" then
			TrinketMenuPerOptions.MainOrient = "HORIZONTAL"
		else
			TrinketMenuPerOptions.MainOrient = "VERTICAL"
		end
		TrinketMenu.OrientWindows()
	end
end

function TrinketMenu.MainFrame_OnMouseDown(self, button)
	if InCombatLockdown() then
		return
	end
	if button == "LeftButton" and TrinketMenuOptions.Locked == "OFF" then
		self:StartMoving()
	end
end

-- Timers

-- Inserts a link into the active chat edit box, returns true if it was inserted
function TrinketMenu.InsertChatLink(link)
	local insertLink = ChatEdit_InsertLink or (ChatFrameUtil and ChatFrameUtil.InsertLink)
	return insertLink and insertLink(link) or false
end

TrinketMenu.TimerPool = { }
TrinketMenu.Timers = { }

function TrinketMenu.InitTimers()
	TrinketMenu.TimerPool = { }
	TrinketMenu.Timers = { }
end

function TrinketMenu.CreateTimer(name, func, delay, rep)
	TrinketMenu.TimerPool[name] = {func = func, delay = delay, rep = rep, elapsed = delay}
end

function TrinketMenu.IsTimerActive(name)
	for i, j in ipairs(TrinketMenu.Timers) do
		if j == name then
			return i
		end
	end
	return nil
end

function TrinketMenu.StartTimer(name, delay)
	local timer = TrinketMenu.TimerPool[name]
	if not timer then
		return -- Not created yet, setup has not run
	end
	timer.elapsed = delay or timer.delay
	if not TrinketMenu.IsTimerActive(name) then
		table.insert(TrinketMenu.Timers, name)
		TrinketMenu_TimersFrame:Show()
	end
end

function TrinketMenu.StopTimer(name)
	local idx = TrinketMenu.IsTimerActive(name)
	if idx then
		table.remove(TrinketMenu.Timers, idx)
		if #TrinketMenu.Timers < 1 then
			TrinketMenu_TimersFrame:Hide()
		end
	end
end

function TrinketMenu.TimersFrame_OnUpdate(elapsed)
	local timerPool
	local toStop
	local snapshot = {unpack(TrinketMenu.Timers)}
	for _, name in ipairs(snapshot) do
		if TrinketMenu.IsTimerActive(name) then
			timerPool = TrinketMenu.TimerPool[name]
			timerPool.elapsed = timerPool.elapsed - elapsed
			if timerPool.elapsed < 0 then
				timerPool.func()
				if timerPool.rep then
					timerPool.elapsed = timerPool.delay
				else
					toStop = toStop or {}
					toStop[#toStop + 1] = name
				end
			end
		end
	end
	if toStop then
		for _, name in ipairs(toStop) do
			TrinketMenu.StopTimer(name)
		end
	end
end

function TrinketMenu.TimerDebug()
	local on = "|cFF00FF00On"
	local off = "|cFFFF0000Off"
	DEFAULT_CHAT_FRAME:AddMessage("|cFF44AAFFTrinketMenu_TimersFrame is "..(TrinketMenu_TimersFrame:IsVisible() and on or off))
	for i in pairs(TrinketMenu.TimerPool) do
		DEFAULT_CHAT_FRAME:AddMessage(i.." is "..(TrinketMenu.IsTimerActive(i) and on or off))
	end
end

-- OnClicks

function TrinketMenu.MainTrinket_OnClick(self, button, down)
	self:SetChecked(false)
	if button == "RightButton" and TrinketMenuOptions.MenuOnRight == "ON" then
		if TrinketMenu_MenuFrame:IsVisible() then
			TrinketMenu_MenuFrame:Hide()
		else
			TrinketMenu.BuildMenu()
		end
	elseif IsShiftKeyDown() and down then
		local link = GetInventoryItemLink("player", self:GetID())
		if link then
			TrinketMenu.InsertChatLink(link)
		end
	elseif IsAltKeyDown() and not down and TrinketMenu.QueueInit then
		local which = self:GetID() - 13
		if TrinketMenuQueue.Enabled[which] then
			TrinketMenu.CombatQueue[self:GetID() - 13] = nil
			TrinketMenuQueue.Enabled[which] = nil
		else
			TrinketMenuQueue.Enabled[which] = true
		end
		TrinketMenu.ReflectQueueEnabled()
		-- Toggle queue
		TrinketMenu.UpdateCombatQueue()
		TrinketMenu.QueueUpdate()
	else
		TrinketMenu.ReflectTrinketUse(self:GetID())
	end
end

function TrinketMenu.MenuTrinket_OnClick(self, button, down)
	self:SetChecked(false)
	local trinket = TrinketMenu.BaggedTrinkets[self:GetID()]
	local link = TrinketMenu.GetContainerItemLink(trinket.bag, trinket.slot)
	-- Without an open chat box, Shift+Click equips and keeps the menu open
	if IsShiftKeyDown() and link and TrinketMenu.InsertChatLink(link) then
		return
	end
	if IsAltKeyDown() then
		local _, _, itemID = string.find(TrinketMenu.GetContainerItemLink(TrinketMenu.BaggedTrinkets[self:GetID()].bag, TrinketMenu.BaggedTrinkets[self:GetID()].slot) or "", "item:(%d+)")
		if not itemID then
			return
		end
		if TrinketMenuPerOptions.Hidden[itemID] then
			TrinketMenuPerOptions.Hidden[itemID] = nil
		else
			TrinketMenuPerOptions.Hidden[itemID] = 1
		end
		TrinketMenu.BuildMenu()
	else
		local slot = (button == "LeftButton") and 13 or 14
		if TrinketMenu.QueueInit then
			local _, _, canCooldown = TrinketMenu.GetContainerItemCooldown(TrinketMenu.BaggedTrinkets[self:GetID()].bag, TrinketMenu.BaggedTrinkets[self:GetID()].slot)
			if canCooldown == 0 or canCooldown == false or TrinketMenuOptions.StopOnSwap == "ON" then -- If incoming trinket can't go on cooldown
				TrinketMenuQueue.Enabled[slot - 13] = nil -- Turn off autoqueue
				TrinketMenu.CombatQueue[slot - 13] = nil
				TrinketMenu.ReflectQueueEnabled()
				TrinketMenu.UpdateCombatQueue()
			end
		end
		-- Equip the exact copy that was clicked, not just any trinket with the same name
		TrinketMenu.EquipTrinketByName(link or trinket.name, slot)
		if not IsShiftKeyDown() and TrinketMenuOptions.KeepOpen == "OFF" then
			TrinketMenu_MenuFrame:Hide()
		end
	end
end

-- Docking

function TrinketMenu.MenuFrame_OnMouseDown(button)
	if InCombatLockdown() then
		return
	end
	if button == "LeftButton" and TrinketMenuOptions.Locked == "OFF" then
		TrinketMenu_MenuFrame:StartMoving()
		if TrinketMenuOptions.KeepDocked == "ON" then
			TrinketMenu.StartTimer("DockingMenu")
		end
	end
end

function TrinketMenu.MenuFrame_OnMouseUp(button)
	if InCombatLockdown() then
		return
	end
	if button == "LeftButton" then
		TrinketMenu.StopTimer("DockingMenu")
		TrinketMenu_MenuFrame:StopMovingOrSizing()
		if TrinketMenuOptions.KeepDocked == "ON" then
			TrinketMenu.DockWindows()
		end
	elseif TrinketMenuOptions.Locked == "OFF" then
		if TrinketMenuPerOptions.MenuOrient == "VERTICAL" then
			TrinketMenuPerOptions.MenuOrient = "HORIZONTAL"
		else
			TrinketMenuPerOptions.MenuOrient = "VERTICAL"
		end
		TrinketMenu.BuildMenu()
	end
end

function TrinketMenu.DockingMenu()
	local main = TrinketMenu_MainFrame
	local menu = TrinketMenu_MenuFrame
	local mainscale = TrinketMenu_MainFrame:GetScale()
	local menuscale = TrinketMenu_MenuFrame:GetScale()
	local near = TrinketMenu.Near
	if near(main:GetRight() * mainscale, menu:GetLeft() * menuscale) then
		if near(main:GetTop() * mainscale, menu:GetTop() * menuscale) then
			TrinketMenuPerOptions.MainDock = "TOPRIGHT"
			TrinketMenuPerOptions.MenuDock = "TOPLEFT"
		elseif near(main:GetBottom() * mainscale, menu:GetBottom() * menuscale) then
			TrinketMenuPerOptions.MainDock = "BOTTOMRIGHT"
			TrinketMenuPerOptions.MenuDock = "BOTTOMLEFT"
		end
	elseif near(main:GetLeft() * mainscale, menu:GetRight() * menuscale) then
		if near(main:GetTop() * mainscale, menu:GetTop() * menuscale) then
			TrinketMenuPerOptions.MainDock = "TOPLEFT"
			TrinketMenuPerOptions.MenuDock = "TOPRIGHT"
		elseif near(main:GetBottom() * mainscale, menu:GetBottom() * menuscale) then
			TrinketMenuPerOptions.MainDock = "BOTTOMLEFT"
			TrinketMenuPerOptions.MenuDock = "BOTTOMRIGHT"
		end
	elseif near(main:GetRight() * mainscale, menu:GetRight() * menuscale) then
		if near(main:GetTop() * mainscale, menu:GetBottom() * menuscale) then
			TrinketMenuPerOptions.MainDock = "TOPRIGHT"
			TrinketMenuPerOptions.MenuDock = "BOTTOMRIGHT"
		elseif near(main:GetBottom() * mainscale, menu:GetTop() * menuscale) then
			TrinketMenuPerOptions.MainDock = "BOTTOMRIGHT"
			TrinketMenuPerOptions.MenuDock = "TOPRIGHT"
		end
	elseif near(main:GetLeft() * mainscale, menu:GetLeft() * menuscale) then
		if near(main:GetTop() * mainscale, menu:GetBottom() * menuscale) then
			TrinketMenuPerOptions.MainDock = "TOPLEFT"
			TrinketMenuPerOptions.MenuDock = "BOTTOMLEFT"
		elseif near(main:GetBottom() * mainscale, menu:GetTop() * menuscale) then
			TrinketMenuPerOptions.MainDock = "BOTTOMLEFT"
			TrinketMenuPerOptions.MenuDock = "TOPLEFT"
		end
	end
	TrinketMenu.ClearDocking()
	_G["TrinketMenu_MainDock_"..TrinketMenuPerOptions.MainDock]:Show()
	_G["TrinketMenu_MenuDock_"..TrinketMenuPerOptions.MenuDock]:Show()
end

function TrinketMenu.MenuMouseover()
	if (not Compat.MouseIsOver(TrinketMenu_MainFrame)) and (not Compat.MouseIsOver(TrinketMenu_MenuFrame)) and not IsShiftKeyDown() and (TrinketMenuOptions.KeepOpen == "OFF") then
		TrinketMenu.StopTimer("MenuMouseover")
		TrinketMenu_MenuFrame:Hide()
	end
end

-- Cooldowns

-- Applies the Blizzard, OmniCC and CCC (ClassicCooldownCount) countdown options to one cooldown frame
local function ReflectCooldownCount(cooldown)
	if not cooldown then
		return
	end
	local options = TrinketMenuOptions
	local useCCC = options.CooldownCountCCC == "ON"
	cooldown:SetHideCountdownNumbers(options.CooldownCountBlizzard ~= "ON")
	-- CCC also honors noCooldownCount, so it is only set when neither text addon may draw
	cooldown.noCooldownCount = options.CooldownCountOmniCC ~= "ON" and not useCCC
	cooldown.noCCC = not useCCC
end

function TrinketMenu.ReflectCooldownCounts()
	ReflectCooldownCount(TrinketMenu_Trinket0 and TrinketMenu_Trinket0.cooldown)
	ReflectCooldownCount(TrinketMenu_Trinket1 and TrinketMenu_Trinket1.cooldown)
	for i = 1, TrinketMenu.MaxTrinkets do
		local menuButton = _G["TrinketMenu_Menu"..i]
		ReflectCooldownCount(menuButton and menuButton.cooldown)
	end
end

function TrinketMenu.UpdateWornCooldowns(maybeGlobal)
	local start, duration, enable = GetInventoryItemCooldown("player", 13)
	CooldownFrame_Set(TrinketMenu_Trinket0Cooldown, start, duration, enable)
	start, duration, enable = GetInventoryItemCooldown("player", 14)
	CooldownFrame_Set(TrinketMenu_Trinket1Cooldown, start, duration, enable)
	if not maybeGlobal then
		TrinketMenu.WriteWornCooldowns()
	end
end

function TrinketMenu.UpdateMenuCooldowns()
	local start, duration, enable
	for i = 1, TrinketMenu.NumberOfTrinkets do
		start, duration, enable = TrinketMenu.GetContainerItemCooldown(TrinketMenu.BaggedTrinkets[i].bag, TrinketMenu.BaggedTrinkets[i].slot)
		CooldownFrame_Set(_G["TrinketMenu_Menu"..i.."Cooldown"], start, duration, enable)
	end
	TrinketMenu.WriteMenuCooldowns()
end

-- Item use

function TrinketMenu.ReflectTrinketUse(slot)
	_G["TrinketMenu_Trinket"..(slot - 13)]:SetChecked(true)
	TrinketMenu.StartTimer("UpdateWornTrinkets")
	local _, _, id = string.find(GetInventoryItemLink("player", slot) or "", "item:(%d+)")
	id = tonumber(id)
	if id then
		TrinketMenuPerOptions.ItemsUsed[id] = 0 -- 0 is an indeterminate state, cooldown will figure if it's worth watching
	end
end

function TrinketMenu.UseInventoryItem(slot)
	slot = tonumber(slot) -- /use 13-14
	if (slot == 13 or slot == 14) and not MerchantFrame:IsVisible() then
		TrinketMenu.ReflectTrinketUse(slot)
	end
end

function TrinketMenu.UseAction(slot)
	local IsEquippedAction = C_ActionBar and C_ActionBar.IsEquippedAction or _G.IsEquippedAction
	if IsEquippedAction and IsEquippedAction(slot) then
		TrinketMenu_TooltipScan:SetOwner(WorldFrame, "ANCHOR_NONE")
		TrinketMenu_TooltipScan:SetAction(slot)
		local _, trinket0 = TrinketMenu.ItemInfo(13)
		local _, trinket1 = TrinketMenu.ItemInfo(14)
		local tooltipLine = _G["TrinketMenu_TooltipScanTextLeft1"]
		if tooltipLine and tooltipLine:GetText() == trinket0 then
			TrinketMenu.ReflectTrinketUse(13)
		elseif tooltipLine and tooltipLine:GetText() == trinket1 then
			TrinketMenu.ReflectTrinketUse(14)
		end
	end
end

-- Tooltips

function TrinketMenu.WornTrinketTooltip(self)
	if TrinketMenuOptions.ShowTooltips == "OFF" then
		return
	end
	local id = self:GetID()
	TrinketMenu.TooltipOwner = self
	TrinketMenu.TooltipType = "INVENTORY"
	TrinketMenu.TooltipSlot = id
	TrinketMenu.TooltipBag = TrinketMenu.CombatQueue[id - 13]
	TrinketMenu.StartTimer("TooltipUpdate", 0)
end

function TrinketMenu.MenuTrinketTooltip(self)
	if TrinketMenuOptions.ShowTooltips == "OFF" then
		return
	end
	local id = self:GetID()
	TrinketMenu.TooltipOwner = self
	TrinketMenu.TooltipType = "BAG"
	TrinketMenu.TooltipBag = TrinketMenu.BaggedTrinkets[id].bag
	TrinketMenu.TooltipSlot = TrinketMenu.BaggedTrinkets[id].slot
	TrinketMenu.StartTimer("TooltipUpdate", 0)
end

function TrinketMenu.ClearTooltip()
	GameTooltip:Hide()
	TrinketMenu.StopTimer("TooltipUpdate")
	TrinketMenu.TooltipType = nil
end

function TrinketMenu.AnchorTooltip(self)
	if TrinketMenuOptions.TooltipFollow == "ON" then
		if self.GetLeft and self:GetLeft() and self:GetLeft() < 400 then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		else
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		end
	else
		GameTooltip_SetDefaultAnchor(GameTooltip, self)
	end
end

-- Updates the tooltip created in the functions above
function TrinketMenu.TooltipUpdate()
	if TrinketMenu.TooltipType then
		local cooldown
		TrinketMenu.AnchorTooltip(TrinketMenu.TooltipOwner)
		if TrinketMenu.TooltipType == "BAG" then
			GameTooltip:SetBagItem(TrinketMenu.TooltipBag, TrinketMenu.TooltipSlot)
			cooldown = TrinketMenu.GetContainerItemCooldown(TrinketMenu.TooltipBag, TrinketMenu.TooltipSlot)
		else
			GameTooltip:SetInventoryItem("player", TrinketMenu.TooltipSlot)
			cooldown = GetInventoryItemCooldown("player", TrinketMenu.TooltipSlot)
		end
		TrinketMenu.ShrinkTooltip(TrinketMenu.TooltipOwner) -- If TinyTooltips on, shrink it
		if TrinketMenu.TooltipType == "INVENTORY" and TrinketMenu.TooltipBag then
			-- Combat queue entries are item links, show just the name
			GameTooltip:AddLine(format(L["Queued"], strmatch(TrinketMenu.TooltipBag, "%[(.-)%]") or TrinketMenu.TooltipBag))
		end
		GameTooltip:Show()
		if cooldown == 0 then
			-- Stop updates if this trinket has no cooldown
			TrinketMenu.TooltipType = nil
			TrinketMenu.StopTimer("TooltipUpdate")
		end
	end

end

-- Normal tooltip for options
function TrinketMenu.OnTooltip(self, line1, line2)
	if TrinketMenuOptions.ShowTooltips == "ON" then
		TrinketMenu.AnchorTooltip(self)
		if line1 then
			GameTooltip:AddLine(line1)
			GameTooltip:AddLine(line2, .8, .8, .8, true)
			GameTooltip:Show()
		else
			local name = self:GetName() or ""
			for i = 1, #TrinketMenu.CheckOptInfo do
				if name == "TrinketMenu_Opt"..TrinketMenu.CheckOptInfo[i][1] and TrinketMenu.CheckOptInfo[i][3] then
					TrinketMenu.OnTooltip(self, TrinketMenu.CheckOptInfo[i][3], TrinketMenu.CheckOptInfo[i][4])
				end
			end
			for i = 1, #TrinketMenu.TooltipInfo do
				if TrinketMenu.TooltipInfo[i][1] == name and TrinketMenu.TooltipInfo[i][2] then
					TrinketMenu.OnTooltip(self, TrinketMenu.TooltipInfo[i][2], TrinketMenu.TooltipInfo[i][3])
				end
			end
		end
	end
end

-- Strip format reordering in global strings
TrinketMenu.ITEM_SPELL_CHARGES = string.gsub(ITEM_SPELL_CHARGES, "%%%d%$d", "%%d")
TrinketMenu.COOLDOWN_REMAINING = string.gsub(COOLDOWN_REMAINING, "%%%a", ".+")

function TrinketMenu.ShrinkTooltip(owner)
	if TrinketMenuOptions.TinyTooltips == "ON" then
		local r, g, b = GameTooltipTextLeft1:GetTextColor()
		local name = GameTooltipTextLeft1:GetText()
		local line, cooldown, charge
		for i = 2, GameTooltip:NumLines() do
			line = _G["GameTooltipTextLeft"..i]
			if line:IsVisible() then
				line = line:GetText() or ""
				if string.find(line, TrinketMenu.COOLDOWN_REMAINING) then
					cooldown = line
				end
				if string.find(line, TrinketMenu.ITEM_SPELL_CHARGES) then
					charge = line
				end
			end
		end
		TrinketMenu.AnchorTooltip(owner)
		GameTooltip:AddLine(name, r, g, b)
		if charge then
			GameTooltip:AddLine(charge, 1, 1, 1)
		end
		if cooldown then
			GameTooltip:AddLine(cooldown, 1, 1, 1)
		end
	end
end

-- Returns true if the item at bag(,slot) is an engineered trinket
function TrinketMenu.IsEngineered(bag, slot)
	local item = slot and TrinketMenu.GetContainerItemLink(bag, slot) or GetInventoryItemLink("player", bag)
	if item then
		local _, _, _, _, _, _, _, _, itemEquipLoc, _, _, classID, subClassID = C_Item.GetItemInfo(item)
		if itemEquipLoc == "INVTYPE_TRINKET" and classID == TrinketMenu.TRADE_GOODS and subClassID == TrinketMenu.DEVICES then
			return true
		end
		if itemEquipLoc == "INVTYPE_TRINKET" then
			TrinketMenu_TooltipScan:SetOwner(WorldFrame, "ANCHOR_NONE")
			TrinketMenu_TooltipScan:SetHyperlink(item)
			for i = 2, TrinketMenu_TooltipScan:NumLines() do
				if string.match(_G["TrinketMenu_TooltipScanTextLeft"..i]:GetText() or "", TrinketMenu.REQUIRES_ENGINEERING) then
					return true
				end
			end
		end
	end
end

-- Returns bag,slot of a free bag space, if one found.  engineering true if only looking for an engineering bag
function TrinketMenu.FindSpace(engineering)
	local bagType
	for i = 4, 0, -1 do
		if i == 0 then
			bagType = TrinketMenu.BAG -- Backpack is always a normal bag
		else
			local bagLink = GetInventoryItemLink("player", TrinketMenu.ContainerIDToInventoryID(i))
			bagType = bagLink and (select(13, C_Item.GetItemInfo(bagLink)))
		end
		if (engineering and bagType == TrinketMenu.ENGINEERING_BAG) or (not engineering and bagType == TrinketMenu.BAG) then
			for j = 1, TrinketMenu.GetContainerNumSlots(i) do
				if not TrinketMenu.GetContainerItemLink(i, j) then
					return i, j
				end
			end
		end
	end
end

-- Combat Queue

-- Item is an item link (equips that exact copy), a name or an id
function TrinketMenu.EquipTrinketByName(item, slot)
	if not item then
		return
	end
	if UnitAffectingCombat("player") or TrinketMenu.IsPlayerReallyDead() or (IsRetail and C_PetBattles.IsInBattle() or false) then
		-- Queue trinket
		local queue = TrinketMenu.CombatQueue
		local which = slot - 13 -- 0 or 1
		if queue[which] == item then
			queue[which] = nil
		elseif queue[1 - which] == item then
			queue[1 - which] = nil
			queue[which] = item
		else
			queue[which] = item
		end
	elseif not CursorHasItem() and not SpellIsTargeting() then
		local _, itemBag, itemSlot = TrinketMenu.FindItem(item)
		if itemBag and itemSlot then
			local itemInfo = TrinketMenu.GetContainerItemInfo(itemBag, itemSlot)
			if itemInfo and not itemInfo.isLocked and not IsInventoryItemLocked(slot) then
				-- Neither container item nor inventory item locked, perform swap
				local directSwap = true -- Assume a direct swap will happen
				if itemBag > 0 then
					local bagLink = GetInventoryItemLink("player", TrinketMenu.ContainerIDToInventoryID(itemBag))
					if bagLink and (select(13, C_Item.GetItemInfo(bagLink))) == TrinketMenu.ENGINEERING_BAG then
						-- Incoming trinket is in an engineering bag
						if not TrinketMenu.IsEngineered(slot) then
							-- Outgoing trinket can't go inside it
							local freeBag, freeSlot = TrinketMenu.FindSpace()
							if freeBag then
								PickupInventoryItem(slot)
								TrinketMenu.PickupContainerItem(freeBag, freeSlot)
								TrinketMenu.PickupContainerItem(itemBag, itemSlot)
								EquipCursorItem(slot)
								directSwap = false
							end
						end
					end
				elseif TrinketMenu.IsEngineered(slot) and not TrinketMenu.IsEngineered(itemBag, itemSlot) then
					-- Outgoing trinket is engineered, incoming trinket is not
					local freeBag, freeSlot = TrinketMenu.FindSpace(true)
					if freeBag then
						-- Move outgoing trinket to engineering bag, equip incoming trinket
						PickupInventoryItem(slot)
						TrinketMenu.PickupContainerItem(freeBag, freeSlot)
						TrinketMenu.PickupContainerItem(itemBag, itemSlot)
						EquipCursorItem(slot)
						directSwap = false
					end
				end
				if directSwap then
					TrinketMenu.PickupContainerItem(itemBag, itemSlot)
					PickupInventoryItem(slot)
				end
				_G["TrinketMenu_Trinket"..(slot - 13).."Icon"]:SetDesaturated(true)
				TrinketMenu.StartTimer("UpdateWornTrinkets") -- In case it's not equipped (stunned, etc)
			end
		end
	end
	TrinketMenu.UpdateCombatQueue()
end

function TrinketMenu.UpdateCombatQueue()
	local _, bag, slot
	for which = 0, 1 do
		local trinket = TrinketMenu.CombatQueue[which]
		local icon = _G["TrinketMenu_Trinket"..which.."Queue"]
		icon:Hide()
		if trinket then
			_, bag, slot = TrinketMenu.FindItem(trinket)
			if bag and slot then
				local info = TrinketMenu.GetContainerItemInfo(bag, slot)
				if info then
					icon:SetTexture(info.iconFileID)
					icon:Show()
				end
			end
		elseif TrinketMenu.QueueInit and TrinketMenuQueue and TrinketMenuQueue.Enabled[which] then
			icon:SetTexture("Interface\\AddOns\\TrinketMenu\\Textures\\TrinketMenu-Gear")
			icon:Show()
		end
	end
end

-- Notify

function TrinketMenu.Notify(msg)
	PlaySound(4146)
	if MikSBT then -- Send via MSBT if it exists
		MikSBT.DisplayMessage(msg, "Notification", true, 255, 0, 0, nil, nil, nil, nil)
	elseif SCT_Display then -- Send via SCT if it exists
		SCT_Display(msg, {r = .2, g = .7, b = .9})
	elseif Parrot then -- Send via Parrot if it exists
		Parrot:ShowMessage(msg, "Notification", true, 255, 0, 0, nil, nil, nil, nil)
	elseif xCT and xCT3 then -- Send via xCT if it exists
		xCT3:AddMessage(msg, 255, 0, 0)
	elseif xCT_Plus then -- Send via xCT+ if it exists
		xCT_Plus:AddMessage("general", msg, {1, 0, 0})
	elseif SHOW_COMBAT_TEXT == "1" and CombatText_AddMessage then -- Or default UI's SCT
		CombatText_AddMessage(msg, CombatText_StandardScroll, .2, .7, .9)
	else
		-- Send vis UIErrorsFrame if neither SCT exists
		UIErrorsFrame:AddMessage(msg, .2, .7, .9, 1, UIERRORS_HOLD_TIME)
	end
	if TrinketMenuOptions.NotifyChatAlso == "ON" then
		DEFAULT_CHAT_FRAME:AddMessage("|cff33b2e5"..msg)
	end
end

function TrinketMenu.CooldownUpdate()
	local start, duration, name, remain
	local toRemove
	for i in pairs(TrinketMenuPerOptions.ItemsUsed) do
		start, duration = TrinketMenu.GetItemCooldown(i)
		if not start then
			toRemove = toRemove or {}
			toRemove[#toRemove + 1] = i
		elseif TrinketMenuPerOptions.ItemsUsed[i] < 3 then
			TrinketMenuPerOptions.ItemsUsed[i] = TrinketMenuPerOptions.ItemsUsed[i] + 1 -- Count for 3 seconds before seeing if this is a real cooldown
		elseif start then
			if start > 0 then
				remain = duration - (GetTime() - start)
				if TrinketMenuPerOptions.ItemsUsed[i] < 5 then
					if remain > 29 then
						TrinketMenuPerOptions.ItemsUsed[i] = 30 -- First actual cooldown greater than 30 seconds, tag it for 30+0 notify
					elseif remain > 5 then
						TrinketMenuPerOptions.ItemsUsed[i] = 5 -- First actual cooldown less than 30 but greater than 5, tag for 0 notify
					end
				end
			end
			if TrinketMenuPerOptions.ItemsUsed[i] == 30 and start > 0 and remain < 30 then
				if TrinketMenuOptions.NotifyThirty == "ON" then
					name = C_Item.GetItemInfo(i)
					if name then
						TrinketMenu.Notify(format(L["ReadySoon"], name))
					end
				end
				TrinketMenuPerOptions.ItemsUsed[i] = 5 -- Tag for just 0 notify now
			elseif TrinketMenuPerOptions.ItemsUsed[i] == 5 and start == 0 then
				if TrinketMenuOptions.Notify == "ON" then
					name = C_Item.GetItemInfo(i)
					if name then
						TrinketMenu.Notify(format(L["Ready"], name))
					end
				end
			end
			if start == 0 then
				toRemove = toRemove or {}
				toRemove[#toRemove + 1] = i
			end
		end
	end
	if toRemove then
		for _, k in ipairs(toRemove) do
			TrinketMenuPerOptions.ItemsUsed[k] = nil
		end
	end
	-- Update cooldown numbers
	if TrinketMenuOptions.CooldownCount == "ON" then
		if TrinketMenu_MainFrame:IsVisible() then
			TrinketMenu.WriteWornCooldowns()
		end
		if TrinketMenu_MenuFrame:IsVisible() then
			TrinketMenu.WriteMenuCooldowns()
		end
	end
end

function TrinketMenu.QueueUpdate()
	if TrinketMenu.PeriodicQueueCheck then
		TrinketMenu.PeriodicQueueCheck()
	end
end

function TrinketMenu.WriteWornCooldowns()
	local start, duration
	start, duration = GetInventoryItemCooldown("player", 13)
	TrinketMenu.WriteCooldown(TrinketMenu_Trinket0Time, start, duration)
	start, duration = GetInventoryItemCooldown("player", 14)
	TrinketMenu.WriteCooldown(TrinketMenu_Trinket1Time, start, duration)
end

function TrinketMenu.WriteMenuCooldowns()
	local start, duration
	for i = 1, TrinketMenu.NumberOfTrinkets do
		start, duration = TrinketMenu.GetContainerItemCooldown(TrinketMenu.BaggedTrinkets[i].bag, TrinketMenu.BaggedTrinkets[i].slot)
		TrinketMenu.WriteCooldown(_G["TrinketMenu_Menu"..i.."Time"], start, duration)
	end
end

function TrinketMenu.WriteCooldown(where, start, duration)
	local cooldown = duration - (GetTime() - start)
	if start == 0 or TrinketMenuOptions.CooldownCount == "OFF" then
		where:SetText("")
	elseif cooldown < 3 and (where:GetText() or "") == "" then
		-- This is a global cooldown. don't display it. not accurate but at least not annoying
	else
		where:SetText((cooldown < 60 and math.floor(cooldown + .5).." s") or (cooldown < 3600 and math.ceil(cooldown / 60).." m") or math.ceil(cooldown / 3600).." h")
	end
end

function TrinketMenu.OnShow()
	TrinketMenuPerOptions.Visible = "ON"
	if TrinketMenuOptions.KeepOpen == "ON" then
		TrinketMenu.BuildMenu()
	end
end

function TrinketMenu.OnHide()
	TrinketMenu_MenuFrame:Hide()
	-- Only remember a hide the user asked for, not a hidden parent (Alt+Z, cinematics) or a pet battle
	if not TrinketMenu_MainFrame:IsShown() and not TrinketMenu.PetBattleHide then
		TrinketMenuPerOptions.Visible = "OFF"
	end
end

function TrinketMenu.ReflectAlpha()
	TrinketMenu_MainFrame:SetAlpha(TrinketMenuPerOptions.Alpha)
	TrinketMenu_MenuFrame:SetAlpha(TrinketMenuPerOptions.Alpha)
end

-- Key bindings

function TrinketMenu.KeyBindingsChanged()
	if TrinketMenuOptions.ShowHotKeys == "ON" then
		local key
		for i = 0, 1 do
			key = GetBindingKey("CLICK TrinketMenu_Trinket"..i..":LeftButton")
			_G["TrinketMenu_Trinket"..i.."HotKey"]:SetText(GetBindingText(key or "", nil, true))
		end
	else
		TrinketMenu_Trinket0HotKey:SetText("")
		TrinketMenu_Trinket1HotKey:SetText("")
	end
end

-- Monitor Range

--function TrinketMenu.ReflectRedRange()
	--if TrinketMenuOptions.RedRange == "ON" then
		--TrinketMenu.StartTimer("RedRange")
	--else
		--TrinketMenu.StopTimer("RedRange")
		--TrinketMenu_Trinket0Icon:SetVertexColor(1, 1, 1)
		--TrinketMenu_Trinket1Icon:SetVertexColor(1, 1, 1)
	--end
--end

--function TrinketMenu.RedRangeUpdate()
	--local item
	--for i = 13, 14 do
		--item = GetInventoryItemLink("player", i)
		--if item and C_Item.IsItemInRange(item, "target") == 0 then
			--_G["TrinketMenu_Trinket"..(i - 13).."Icon"]:SetVertexColor(1, .3, .3)
		--else
			--_G["TrinketMenu_Trinket"..(i - 13).."Icon"]:SetVertexColor(1, 1, 1)
		--end
	--end
--end
