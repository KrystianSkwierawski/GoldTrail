local addonName, A = ...
local PIN = "SzlakZlotaFarmPinTemplate"
local provider, displayed, guidedRow, guidedStops

SzlakZlotaFarmPinMixin = {}

local pinMethods = {}
function pinMethods:OnLoad()
    self:UseFrameLevelType("PIN_FRAME_LEVEL_AREA_POI")
end

function pinMethods:IsMouseClickEnabled()
    return false
end

function pinMethods:IsMouseMotionEnabled()
    return true
end

function pinMethods:ApplyFrameLevel()
    MapCanvasPinMixin.ApplyFrameLevel(self)
    local api = OpenMapAPI
    if api and api.IsStitched and api.ArtTopLevel and api.IsStitched() then
        local level = api.ArtTopLevel()
        if level and self:GetFrameLevel() <= level then self:SetFrameLevel(level + 1) end
    end
end

function pinMethods:OnAcquired(stop, index, count)
    self:SetPosition(stop.x, stop.y)
    self.title = stop.title
    self.coordinates = string.format("%.1f, %.1f", stop.x * 100, stop.y * 100)
    self.Number:SetText(count > 1 and index or "")
end

function pinMethods:OnMouseEnter()
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(self.title)
    GameTooltip:AddLine(self.coordinates, 1, 1, 1)
    GameTooltip:Show()
end

function pinMethods:OnMouseLeave()
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

pinMethods.OnReleased = pinMethods.OnMouseLeave

local function refreshPins(self)
    self:RemoveAllData()
    local map = self:GetMap()
    if not displayed or map:GetMapID() ~= displayed[1].map then return end
    for index, stop in ipairs(displayed) do
        map:AcquirePin(PIN, stop, index, #displayed)
    end
end

local function showPins(stops)
    displayed = stops
    if not provider then
        if not (WorldMapFrame and MapCanvasDataProviderMixin and MapCanvasPinMixin) then return false end
        Mixin(SzlakZlotaFarmPinMixin, MapCanvasPinMixin, pinMethods)
        provider = CreateFromMixins(MapCanvasDataProviderMixin)
        function provider:RemoveAllData() self:GetMap():RemoveAllPinsByTemplate(PIN) end
        provider.RefreshAllData = refreshPins
        provider.OnMapChanged = refreshPins
        WorldMapFrame:AddDataProvider(provider)
    end
    provider:RefreshAllData()
    -- OpenMap can rebuild its stitched art on the frame after the map opens.
    if OpenMapAPI then
        C_Timer.After(0, function()
            if WorldMapFrame:IsShown() then provider:RefreshAllData() end
        end)
    end
    return true
end

function A.FarmSpot(row)
    return row and (row.spot or A.farmSpots[row.id] or A.farmSpots[row.campKey])
end

local function orderStops(spot, row)
    local pending, stops = {}, {}
    for i, point in ipairs(spot.points) do pending[i] = point end

    local x, y
    if C_Map.GetBestMapForUnit("player") == spot.map then
        local position = C_Map.GetPlayerMapPosition(spot.map, "player")
        if position then x, y = position:GetXY() end
    end
    local width, height
    if C_Map.GetMapWorldSize then width, height = C_Map.GetMapWorldSize(spot.map) end
    width, height = width or 1, height or 1
    while #pending > 0 do
        local nearest, shortest = 1, math.huge
        if x and y then
            for index, point in ipairs(pending) do
                local distance = ((point.x - x) * width)^2 + ((point.y - y) * height)^2
                if distance < shortest then nearest, shortest = index, distance end
            end
        end
        local point = table.remove(pending, nearest)
        x, y = point.x, point.y
        stops[#stops + 1] = { map = spot.map, x = x, y = y, title = row.name }
    end
    return stops
end

function A.ShowFarmMap(row)
    local spot = A.FarmSpot(row)
    if not spot then return false end
    if InCombatLockdown() then
        A.Message("Poczekaj na koniec walki, aby wyznaczyć szlak.")
        return false
    end

    local api = ShortestPathForever and ShortestPathForever.API
    local guiding = guidedRow == row.id and api and api.CurrentStop and api.CurrentStop(addonName)
    local stops = guiding and guidedStops or orderStops(spot, row)
    local first = stops[1]
    if not guiding and api then
        if api.NavigateRoute then
            guiding = api.NavigateRoute(addonName, stops)
        elseif api.Navigate then
            guiding = api.Navigate(addonName, first.map, first.x, first.y, first.title)
        end
        if guiding then guidedRow, guidedStops = row.id, stops end
    end

    local map = WorldMapFrame
    local visible = map and map:IsShown() and map:GetMapID() == spot.map
    if not visible and not (InputUtil and InputUtil.IsGamepadUIEnabled and InputUtil.IsGamepadUIEnabled()) then
        if ForeverCore and ForeverCore.OpenMap then
            ForeverCore.OpenMap(spot.map)
        elseif securecallfunction and C_Map.OpenWorldMap then
            securecallfunction(C_Map.OpenWorldMap, spot.map)
        end
    end
    local marked = showPins(stops)
    map = WorldMapFrame
    local shown = map and map:IsShown() and map:GetMapID() == spot.map and marked
    if not shown then
        local zone = C_Map.GetMapInfo(spot.map)
        A.Message(string.format("Spot możesz znaleźć na mapie %s (%.1f, %.1f).",
            zone and zone.name or row.subtitle, first.x * 100, first.y * 100))
    elseif not guiding then
        A.Message(api and "Punkty farmy są na mapie. Shortest Path Forever nie uruchomił prowadzenia."
            or "Punkty farmy są na mapie. Prowadzenie jest dostępne z dodatkiem Shortest Path Forever.")
    end
    return shown
end
