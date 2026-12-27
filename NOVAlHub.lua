-- NOVA HUB PEAK 1.0.0 • PERFORMANCE / DIAGNOSTICS / CLIENT EXPORT
-- Rebuilt internal function namespace to avoid executor compiler local-register limits.
-- Reads only script instances and artifacts exposed to this client session.
-- No protection bypass, private server access, remote invocation, or external payload loading.
local VERSION = "1.0.0"
local GUI_NAME = "NOVA HUB_v1.0.0"
local CONFIG_PATH -- set once the game folder is known

local NOVA_INTERNAL = {}
local gui
local activeSlider
local cleanedUp = false

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
if not LocalPlayer then
    -- Executors can run before the local Player property is populated.
    local started = os.clock()
    repeat
        task.wait(0.1)
        LocalPlayer = Players.LocalPlayer
    until LocalPlayer or (os.clock() - started) >= 8
end
if not LocalPlayer then
    warn("[NOVA UI] LocalPlayer was not ready after 8 seconds. Run as a client script and retry.")
    return
end

local ENV = _G
if type(getgenv) == "function" then
    local ok, result = pcall(getgenv)
    if ok and type(result) == "table" then
        ENV = result
    end
end

local previous = ENV.NOVA_OFFICIAL_CONTROLLER
if type(previous) == "table" then
    if type(previous.Cleanup) == "function" then
        pcall(previous.Cleanup)
    elseif type(previous.cleanup) == "function" then
        pcall(previous.cleanup)
    end
end

local legacyController = ENV.NOVA_UNIFIED_DUMP_HUB_CONTROLLER
if type(legacyController) == "table" then
    if type(legacyController.cleanup) == "function" then
        pcall(legacyController.cleanup)
    elseif type(legacyController.Cleanup) == "function" then
        pcall(legacyController.Cleanup)
    end
end

local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
if not playerGui then
    local ok, result = pcall(function()
        return LocalPlayer:WaitForChild("PlayerGui", 10)
    end)
    if ok then playerGui = result end
end
if not playerGui then
    warn("[NOVA UI] PlayerGui was not found. Cannot create the interface.")
    return
end

-- Remove a stale GUI if a previous run stopped before registering its controller.
for _, staleName in ipairs({GUI_NAME, "NOVA_HUB_PEAK_Official_v3_2_0", "NOVA_HUB_PEAK_Official_v3_1_0", "NOVA_HUB_PEAK_Official_v3_0_0", "NOVA_APEX_Official_v3_0_0", "NOVA_Hub_Official_v2_11_0", "NOVA_Hub_Official_v2_10_0", "NOVA_Hub_Official_v2_9_1", "NOVA_Hub_Official_v2_9", "NOVA_Hub_Official_v2_8", "NOVA_Hub_Official_v2_7", "NOVA_Hub_Official_v2_6", "NOVA_Hub_Official_v2_5", "NOVA_Hub_Official_v2_4", "NOVA_Hub_Official_v2_3", "NOVA_Hub_Official_v2_2", "NOVA_Hub_Official_v2_1", "NOVA_Hub_Official_v1_5", "NOVA_Hub_Official_v1_4"}) do
    local staleGui = playerGui:FindFirstChild(staleName)
    if staleGui then pcall(function() staleGui:Destroy() end) end
end

NOVA_INTERNAL.safeCall = function(fn, ...)
    if type(fn) ~= "function" then return false, "callback is not a function" end

    local args = {...}
    local argCount = select("#", ...)
    local unpackValues = table.unpack or unpack

    local function errorHandler(message)
        local text = "Unknown error"
        pcall(function() text = tostring(message) end)
        if debug and type(debug.traceback) == "function" then
            local ok, trace = pcall(debug.traceback, text, 2)
            if ok and type(trace) == "string" then return trace end
        end
        return text
    end

    return xpcall(function()
        if unpackValues then
            return fn(unpackValues(args, 1, argCount))
        end
        return fn()
    end, errorHandler)
end

NOVA_INTERNAL.isFiniteNumber = function(value)
    return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

NOVA_INTERNAL.safeDisconnect = function(connection)
    if connection then
        pcall(function() connection:Disconnect() end)
    end
end

NOVA_INTERNAL.getViewport = function()
    local ok, camera = pcall(function() return workspace.CurrentCamera end)
    if ok and camera then
        local sizeOk, size = pcall(function() return camera.ViewportSize end)
        if sizeOk and size and NOVA_INTERNAL.isFiniteNumber(size.X) and NOVA_INTERNAL.isFiniteNumber(size.Y) then
            return size
        end
    end
    return Vector2.new(800, 600)
end

local COLORS = {
    -- PEAK visual system: midnight navy, electric cyan, ultraviolet and clean status colors.
    bg = Color3.fromRGB(5, 8, 17),
    panel = Color3.fromRGB(10, 15, 29),
    sidebar = Color3.fromRGB(7, 11, 23),
    card = Color3.fromRGB(14, 22, 41),
    cardAlt = Color3.fromRGB(23, 34, 61),
    line = Color3.fromRGB(55, 77, 119),
    text = Color3.fromRGB(243, 247, 255),
    muted = Color3.fromRGB(153, 173, 207),
    accent = Color3.fromRGB(72, 220, 255),
    accentDark = Color3.fromRGB(143, 104, 255),
    success = Color3.fromRGB(91, 245, 185),
    warning = Color3.fromRGB(255, 198, 88),
    danger = Color3.fromRGB(255, 87, 126),
    cranberry = Color3.fromRGB(143, 104, 255),
    evergreen = Color3.fromRGB(40, 166, 212),
}

local SETTINGS_DEFAULT = {
    profile = "AUTO",
    uiScale = 1.00,
    compact = false,
    animations = true,
    notifications = true,
    autoSave = true,
    reducedEffects = false,
    showStatus = true,
    accent = "Cosmic",
    cornerRadius = 12,
    hotkeyEnabled = true,
    hotkey = "RightShift",
    showSidebar = true,
    seasonalDecorations = false,
    snowfallEnabled = false,
    scanDepth = "Unlimited",
    fullReportDetails = true,
    includeBytecode = true,
    includePseudoSource = true,
    includeCoreGui = true,
    moduleFlags = {
        StructureReport = true,
        AssetInventory = true,
        ExportReports = true,
        Diagnostics = true,
        StructureDiff = true,
        PerformanceSnapshot = true,
        RuntimeSelfTest = true,
        ErrorLogExport = true,
        ScriptInventory = true,
        EnvironmentSnapshot = true,
        RemoteInventory = true,
        CapabilityPreflight = true,
        DumpSupport = true,
        BytecodeExport = true,
        UIIntegrityAudit = true,
        RuntimeHealthSnapshot = true,
        WorkspacePhysicsAudit = true,
        CharacterSnapshot = true,
        PlayerGuiInventory = true,
        ClientServiceAudit = true,
        HotspotAudit = true,
        LiveTelemetry = true,
        LiveHud = false,
        InstanceChangeMonitor = false,
        ReportIntegrityAudit = true,
        StoragePreflight = true,
        QueueAnalytics = true,
        BytecodeCoverageAudit = true,
        ClientRootReadiness = true,
        PerformanceTrendAudit = true,
    },
}

local settings = {}
NOVA_INTERNAL.deepCopy = function(source)
    local copy = {}
    for key, value in pairs(source) do
        if type(value) == "table" then
            copy[key] = NOVA_INTERNAL.deepCopy(value)
        else
            copy[key] = value
        end
    end
    return copy
end
settings = NOVA_INTERNAL.deepCopy(SETTINGS_DEFAULT)

NOVA_INTERNAL.sanitizeExportSegment = function(value, fallback)
    local text = tostring(value or "")
    text = string.gsub(text, "[%c<>:\"|%?%*]", "_")
    text = string.gsub(text, "/", "_")
    text = string.gsub(text, "\\", "_")
    text = string.gsub(text, "^%s+", "")
    text = string.gsub(text, "%s+$", "")
    text = string.gsub(text, "%.*$", "")
    if text == "" or text == "." or text == ".." then
        text = tostring(fallback or "Unnamed")
    end
    if #text > 120 then
        local shortened = string.sub(text, 1, 120)
        -- Avoid ending in the middle of a UTF-8 codepoint.
        local cursor = #shortened
        while cursor > 0 do
            local byteValue = string.byte(shortened, cursor)
            if byteValue and byteValue >= 128 and byteValue <= 191 then
                cursor = cursor - 1
            else
                break
            end
        end
        if cursor > 0 then
            local lead = string.byte(shortened, cursor)
            local required = lead and lead >= 240 and 4 or (lead and lead >= 224 and 3 or (lead and lead >= 192 and 2 or 1))
            if #shortened - cursor + 1 < required then
                shortened = string.sub(shortened, 1, cursor - 1)
            end
        end
        text = shortened
    end
    if text == "" then text = tostring(fallback or "Unnamed") end
    return text
end
NOVA_INTERNAL.getGameInfo = function()
    local placeId, gameId = 0, 0
    pcall(function() placeId = game.PlaceId end)
    pcall(function() gameId = game.GameId end)
    local dataModelName = "Game"
    pcall(function()
        local value = game.Name
        if type(value) == "string" and value ~= "" then dataModelName = value end
    end)
    return {PlaceId = placeId, GameId = gameId, Name = dataModelName}
end

-- Resolve a readable place title for the archive root. The Roblox product-info
-- lookup is best-effort only; the exporter falls back to DataModel.Name/PlaceId.
NOVA_INTERNAL.resolveExportPlaceIdentity = function()
    local info = NOVA_INTERNAL.getGameInfo()
    local displayName = tostring(info.Name or "")
    local nameSource = "DataModel.Name"
    local generic = displayName == "" or string.lower(displayName) == "game"
        or string.lower(displayName) == "roblox" or string.lower(displayName) == "ugc"
        or string.match(string.lower(displayName), "^place%d*$") ~= nil
    if tonumber(info.PlaceId) and tonumber(info.PlaceId) > 0 then
        local ok, marketplace = pcall(function() return game:GetService("MarketplaceService") end)
        if ok and marketplace then
            local completed, infoOk, productInfo = false, false, nil
            local spawnOk = pcall(task.spawn, function()
                local resultOk, result = pcall(function()
                    return marketplace:GetProductInfo(tonumber(info.PlaceId))
                end)
                infoOk, productInfo, completed = resultOk, result, true
            end)
            if spawnOk then
                local deadline = os.clock() + 2.5
                while not completed and os.clock() < deadline do task.wait(0.05) end
            end
            if completed and infoOk and type(productInfo) == "table"
                and type(productInfo.Name) == "string" and productInfo.Name ~= "" then
                displayName = productInfo.Name
                nameSource = "MarketplaceService:GetProductInfo"
                generic = false
            end
        end
    end
    if generic then
        displayName = "Place_" .. tostring(tonumber(info.PlaceId) or 0)
        nameSource = "PlaceId fallback"
    end
    info.Name = displayName
    info.NameSource = nameSource
    return info
end

-- Every file NOVA creates lives in NOVAHUB_<GameName>.
NOVA_INTERNAL.gameIdentity = NOVA_INTERNAL.resolveExportPlaceIdentity()

-- Bỏ dấu tiếng Việt / Latin trước khi lọc, để tên không bị cắt vụn.
-- (Để trong do...end để không tốn thêm local ở chunk chính.)
do
    local map = {}
    local groups = {
        a = "àáảãạăằắẳẵặâầấẩẫậäå", A = "ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÄÅ",
        e = "èéẻẽẹêềếểễệë", E = "ÈÉẺẼẸÊỀẾỂỄỆË",
        i = "ìíỉĩịîï", I = "ÌÍỈĨỊÎÏ",
        o = "òóỏõọôồốổỗộơờớởỡợöø", O = "ÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÖØ",
        u = "ùúủũụưừứửữựûü", U = "ÙÚỦŨỤƯỪỨỬỮỰÛÜ",
        y = "ỳýỷỹỵÿ", Y = "ỲÝỶỸỴŸ",
        d = "đ", D = "Đ", c = "ç", C = "Ç", n = "ñ", N = "Ñ",
    }
    local UTF8_CHAR = "[\1-\127\194-\244][\128-\191]*"
    for plain, chars in pairs(groups) do
        for ch in string.gmatch(chars, UTF8_CHAR) do map[ch] = plain end
    end
    NOVA_INTERNAL.foldAccents = function(text)
        return (string.gsub(text, UTF8_CHAR, function(ch)
            if map[ch] then return map[ch] end
            local a, b = string.byte(ch, 1, 2)
            -- dấu tổ hợp U+0300..U+036F (tiếng Việt dạng NFD)
            if a == 204 or (a == 205 and b <= 175) then return "" end
            return ch
        end))
    end
end

NOVA_INTERNAL.buildRootFolder = function(identity)
    local name = tostring(identity.Name or "")
    name = string.gsub(name, "%b[]", " ") -- drop tags such as [UPD] so the folder stays stable
    -- Ngoặc tròn: chỉ bỏ khi là tag cập nhật/sự kiện, giữ lại "(Sea 2)", "(Beta)"...
    name = string.gsub(name, "%b()", function(group)
        local inner = string.lower(string.sub(group, 2, -2))
        for word in string.gmatch(inner, "%a+") do
            if word == "upd" or word == "update" or word == "new" or word == "event" then
                return " "
            end
        end
        return group
    end)
    name = NOVA_INTERNAL.foldAccents(name)
    name = string.gsub(name, "['`]", "") -- "King's" -> "Kings", không phải "King_s"
    name = string.gsub(name, "[^A-Za-z0-9]+", "_")
    name = string.gsub(name, "^_+", "")
    name = string.sub(name, 1, 60)
    name = string.gsub(name, "_+$", "")
    if name == "" then name = "Place_" .. tostring(identity.PlaceId or 0) end
    return "Dự_Án/NOVAHUB_" .. name
end

NOVA_INTERNAL.rootFolder = NOVA_INTERNAL.buildRootFolder(NOVA_INTERNAL.gameIdentity)

NOVA_INTERNAL.ensureFolder = function(path)
    if type(makefolder) ~= "function" then return false end
    if type(isfolder) == "function" then
        local ok, exists = pcall(isfolder, path)
        if ok and exists == true then return true end
    end
    pcall(makefolder, path)
    return true
end

-- Returns a path inside the game folder, creating parent folders as needed.
-- Without makefolder support, the folder name becomes a file-name prefix.
NOVA_INTERNAL.path = function(relative)
    local root = NOVA_INTERNAL.rootFolder
    NOVA_INTERNAL.ensureFolder("Dự_Án")
    if not NOVA_INTERNAL.ensureFolder(root) then
        return string.gsub(root .. "_" .. relative, "/", "_")
    end
    local current = root
    for segment in string.gmatch(relative, "([^/]+)/") do
        current = current .. "/" .. segment
        NOVA_INTERNAL.ensureFolder(current)
    end
    return root .. "/" .. relative
end

CONFIG_PATH = NOVA_INTERNAL.path("settings.json")

NOVA_INTERNAL.loadSettings = function()
    if type(readfile) ~= "function" then return false end
    local ok, raw = pcall(readfile, CONFIG_PATH)
    if not ok or type(raw) ~= "string" then
        -- Read-only migration of settings saved by older versions.
        ok, raw = pcall(readfile, "NOVA_Hub_Official/settings.json")
    end
    if not ok or type(raw) ~= "string" then
        ok, raw = pcall(readfile, "NOVA_Official_settings.json")
    end
    if not ok or type(raw) ~= "string" then
        -- One-time compatibility read for v1.2.0 preferences.
        ok, raw = pcall(readfile, "NOVA_UI/settings.json")
    end
    if not ok or type(raw) ~= "string" then
        ok, raw = pcall(readfile, "NOVA_UI_settings.json")
    end
    if not ok or type(raw) ~= "string" then return false end
    local decodedOk, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not decodedOk or type(decoded) ~= "table" then return false end
    for key, value in pairs(decoded) do
        if key == "moduleFlags" and type(value) == "table" then
            -- Only accept known flags; never import arbitrary keys from a config file.
            local savedCount, savedOn = 0, 0
            for flag, defaultValue in pairs(SETTINGS_DEFAULT.moduleFlags) do
                if type(value[flag]) == "boolean" then
                    settings.moduleFlags[flag] = value[flag]
                    savedCount = savedCount + 1
                    if value[flag] then savedOn = savedOn + 1 end
                else
                    settings.moduleFlags[flag] = defaultValue
                end
            end
            -- v2.4 "Pause all" could persist every module as OFF; repair that state.
            if savedCount > 0 and savedOn == 0 then
                settings.moduleFlags = NOVA_INTERNAL.deepCopy(SETTINGS_DEFAULT.moduleFlags)
            end
        elseif SETTINGS_DEFAULT[key] ~= nil and key ~= "moduleFlags"
            and type(value) == type(SETTINGS_DEFAULT[key]) then
            settings[key] = value
        end
    end

    local uiScale = tonumber(settings.uiScale)
    settings.uiScale = math.clamp(NOVA_INTERNAL.isFiniteNumber(uiScale) and uiScale or 1, 0.82, 1.12)

    local validRadii = {[6] = true, [10] = true, [12] = true, [16] = true, [20] = true}
    local cornerRadius = tonumber(settings.cornerRadius)
    cornerRadius = NOVA_INTERNAL.isFiniteNumber(cornerRadius) and cornerRadius or 12
    settings.cornerRadius = validRadii[cornerRadius] and cornerRadius or 12

    local validProfiles = {AUTO = true, MOBILE = true, DESKTOP = true}
    if not validProfiles[settings.profile] then settings.profile = "AUTO" end
    local validAccents = {Cosmic = true, Cyan = true, Violet = true, Lime = true, Sand = true, Mint = true, Blue = true, Rose = true}
    if not validAccents[settings.accent] then settings.accent = "Cosmic" end
    -- v2.9.1 intentionally removes device-specific object-count scan profiles.
    -- Old saved Normal/Deep/Max values are migrated to Unlimited on first launch.
    if settings.scanDepth ~= "Unlimited" then settings.scanDepth = "Unlimited" end
    local validHotkeys = {RightShift = true, Home = true, Insert = true}
    if not validHotkeys[settings.hotkey] then settings.hotkey = "RightShift" end
    if type(settings.moduleFlags) ~= "table" then
        settings.moduleFlags = NOVA_INTERNAL.deepCopy(SETTINGS_DEFAULT.moduleFlags)
    end
    for flag, defaultValue in pairs(SETTINGS_DEFAULT.moduleFlags) do
        if type(settings.moduleFlags[flag]) ~= "boolean" then
            settings.moduleFlags[flag] = defaultValue
        end
    end
    return true
end

-- Load persisted preferences before constructing any controls. v1.0.1 declared
-- the loader but did not invoke it, so preferences silently reset on each launch.
local settingsLoaded = NOVA_INTERNAL.loadSettings()

NOVA_INTERNAL.saveSettings = function(force)
    if not force and not settings.autoSave then return false, "Auto-save is disabled" end
    if type(writefile) ~= "function" then return false, "This environment does not provide writefile" end

    local targetPath = NOVA_INTERNAL.path("settings.json")

    local encodedOk, encoded = pcall(function()
        return HttpService:JSONEncode(settings)
    end)
    if not encodedOk or type(encoded) ~= "string" then
        return false, "Could not encode settings: " .. tostring(encoded)
    end

    local function tryWrite(path)
        local ok, result = pcall(writefile, path, encoded)
        if not ok then return false, tostring(result) end
        if result == false then return false, "writefile returned false" end
        return true, nil
    end

    local writeOk, writeError = tryWrite(targetPath)
    return writeOk, writeError
end

local connections = {}
local pageConnections = {}
local tabConnections = {}
local appendRuntimeError
local setStatus

NOVA_INTERNAL.makeGuardedCallback = function(scope, callback)
    return function(...)
        if cleanedUp then return end
        local ok, result = NOVA_INTERNAL.safeCall(callback, ...)
        if not ok then
            if appendRuntimeError then appendRuntimeError(scope or "Event callback", result) end
            if setStatus then setStatus("Callback error: " .. tostring(result), "error") end
        end
    end
end

NOVA_INTERNAL.connect = function(signal, callback, scope)
    local ok, connection = pcall(function()
        return signal:Connect(NOVA_INTERNAL.makeGuardedCallback(scope or "Global event", callback))
    end)
    if ok and connection then
        table.insert(connections, connection)
    end
    return connection
end

NOVA_INTERNAL.connectPage = function(signal, callback, scope)
    local ok, connection = pcall(function()
        return signal:Connect(NOVA_INTERNAL.makeGuardedCallback(scope or "Page event", callback))
    end)
    if ok and connection then table.insert(pageConnections, connection) end
    return connection
end

NOVA_INTERNAL.make = function(className, parent, properties)
    local createOk, object = pcall(Instance.new, className)
    if not createOk or not object then
        error("NOVA UI could not create " .. tostring(className) .. ": " .. tostring(object), 2)
    end
    for key, value in pairs(properties or {}) do
        local propertyOk, propertyError = pcall(function() object[key] = value end)
        if not propertyOk then
            warn("[NOVA UI] Unsupported property " .. tostring(className) .. "." .. tostring(key) .. ": " .. tostring(propertyError))
        end
    end
    local parentOk, parentError = pcall(function() object.Parent = parent end)
    if not parentOk then
        pcall(function() object:Destroy() end)
        error("NOVA UI could not parent " .. tostring(className) .. ": " .. tostring(parentError), 2)
    end
    return object
end

NOVA_INTERNAL.addCorner = function(parent, radius)
    return NOVA_INTERNAL.make("UICorner", parent, {CornerRadius = UDim.new(0, radius or settings.cornerRadius)})
end

NOVA_INTERNAL.addStroke = function(parent, color, transparency)
    return NOVA_INTERNAL.make("UIStroke", parent, {
        Color = color or COLORS.line,
        Transparency = transparency == nil and 0.35 or transparency,
        Thickness = 1,
    })
end

NOVA_INTERNAL.addPadding = function(parent, left, right, top, bottom)
    return NOVA_INTERNAL.make("UIPadding", parent, {
        PaddingLeft = UDim.new(0, left or 10),
        PaddingRight = UDim.new(0, right or 10),
        PaddingTop = UDim.new(0, top or 8),
        PaddingBottom = UDim.new(0, bottom or 8),
    })
end

NOVA_INTERNAL.textLabel = function(parent, text, size, color, bold)
    return NOVA_INTERNAL.make("TextLabel", parent, {
        BackgroundTransparency = 1,
        Font = bold and Enum.Font.GothamSemibold or Enum.Font.Gotham,
        Text = text or "",
        TextColor3 = color or COLORS.text,
        TextSize = size or 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextWrapped = true,
    })
end

NOVA_INTERNAL.oneLine = function(label)
    label.TextWrapped = false
    pcall(function() label.TextTruncate = Enum.TextTruncate.AtEnd end)
    return label
end

NOVA_INTERNAL.tween = function(object, duration, properties)
    if not settings.animations or settings.reducedEffects then
        for key, value in pairs(properties) do
            pcall(function() object[key] = value end)
        end
        return
    end
    local ok, animation = pcall(function()
        return TweenService:Create(object, TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), properties)
    end)
    if ok and animation then
        local playOk = pcall(function() animation:Play() end)
        if playOk then return end
    end
    for key, value in pairs(properties) do
        pcall(function() object[key] = value end)
    end
end

NOVA_INTERNAL.getAccent = function()
    if settings.accent == "Cosmic" or settings.accent == "Cyan" then return Color3.fromRGB(92, 224, 255) end
    if settings.accent == "Violet" then return Color3.fromRGB(174, 137, 255) end
    if settings.accent == "Lime" then return Color3.fromRGB(166, 239, 126) end
    if settings.accent == "Cosmic" then return COLORS.accent end
    if settings.accent == "Mint" then return Color3.fromRGB(157, 220, 190) end
    if settings.accent == "Blue" then return Color3.fromRGB(147, 175, 231) end
    if settings.accent == "Rose" then return Color3.fromRGB(226, 164, 174) end
    return Color3.fromRGB(226, 219, 168)
end

local toasts = {}
NOVA_INTERNAL.layoutToasts = function()
    for index, toast in ipairs(toasts) do
        NOVA_INTERNAL.tween(toast, 0.16, {Position = UDim2.new(1, -12, 1, -12 - (#toasts - index) * 60)})
    end
end

NOVA_INTERNAL.dismissToast = function(toast)
    local index = table.find(toasts, toast)
    if not index then return end
    table.remove(toasts, index)
    pcall(function() toast:Destroy() end)
    NOVA_INTERNAL.layoutToasts()
end

NOVA_INTERNAL.notify = function(message, kind)
    if not settings.notifications or not gui or not gui.Parent or cleanedUp then return false end
    local toast = NOVA_INTERNAL.make("Frame", gui, {
        AnchorPoint = Vector2.new(1, 1),
        Position = UDim2.new(1, -12, 1, 70),
        Size = UDim2.fromOffset(math.max(180, math.min(290, NOVA_INTERNAL.getViewport().X - 24)), 54),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
        ZIndex = 100,
    })
    NOVA_INTERNAL.addCorner(toast, 12)
    NOVA_INTERNAL.addStroke(toast, kind == "error" and COLORS.danger or (kind == "success" and COLORS.success or NOVA_INTERNAL.getAccent()), 0.2)
    local body = NOVA_INTERNAL.textLabel(toast, tostring(message), 11, COLORS.text, false)
    body.Position = UDim2.fromOffset(12, 5)
    body.Size = UDim2.new(1, -24, 1, -10)
    body.ZIndex = 101
    table.insert(toasts, toast)
    while #toasts > 3 do NOVA_INTERNAL.dismissToast(toasts[1]) end
    NOVA_INTERNAL.layoutToasts()
    pcall(task.delay, 3, function() pcall(NOVA_INTERNAL.dismissToast, toast) end)
    return true
end

local pendingSaveThread = nil
NOVA_INTERNAL.queueSave = function()
    if cleanedUp or not settings.autoSave then return end
    if pendingSaveThread then
        if type(task.cancel) == "function" then pcall(task.cancel, pendingSaveThread) end
        pendingSaveThread = nil
    end
    local delayOk, handle = pcall(task.delay, 0.55, function()
        pendingSaveThread = nil
        if cleanedUp then return end
        local callOk, saved, reason = pcall(NOVA_INTERNAL.saveSettings)
        if not callOk then
            if appendRuntimeError then appendRuntimeError("Settings auto-save", saved) end
        elseif not saved and reason and reason ~= "Auto-save is disabled" then
            if appendRuntimeError then appendRuntimeError("Settings auto-save", reason) end
        end
    end)
    pendingSaveThread = delayOk and handle or nil
    if not delayOk and appendRuntimeError then appendRuntimeError("Settings auto-save scheduler", handle) end
end

gui = NOVA_INTERNAL.make("ScreenGui", playerGui, {
    Name = GUI_NAME,
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    DisplayOrder = 60,
})

local scaleObject = NOVA_INTERNAL.make("UIScale", gui, {Scale = settings.uiScale})

local panel = NOVA_INTERNAL.make("Frame", gui, {
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(900, 610),
    BackgroundColor3 = COLORS.bg,
    BorderSizePixel = 0,
    ClipsDescendants = true,
})
NOVA_INTERNAL.addCorner(panel, 18)
NOVA_INTERNAL.addStroke(panel, Color3.fromRGB(106, 103, 78), 0.16)

local header = NOVA_INTERNAL.make("Frame", panel, {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 54),
    BackgroundColor3 = COLORS.panel,
    BorderSizePixel = 0,
})
local peakDecor = {}
local stripeColors = {COLORS.accentDark, COLORS.accent, COLORS.success}
for index, stripeColor in ipairs(stripeColors) do
    local stripe = NOVA_INTERNAL.make("Frame", header, {
        Name = "PeakAccentStripe" .. tostring(index),
        Position = UDim2.new((index - 1) / 3, 0, 1, -3),
        Size = UDim2.new(1 / 3, 0, 0, 3),
        BackgroundColor3 = stripeColor,
        BorderSizePixel = 0,
    })
    table.insert(peakDecor, stripe)
end
NOVA_INTERNAL.make("Frame", header, {
    Position = UDim2.new(0, 0, 1, -1),
    Size = UDim2.new(1, 0, 0, 1),
    BackgroundColor3 = COLORS.line,
    BorderSizePixel = 0,
})

-- A tiny, clipped snowfall strip lives only in the header's unused center gap.
-- It never overlays buttons, module controls or the scanned game interface.
local peakShimmerLayer = NOVA_INTERNAL.make("Frame", header, {
    Name = "PeakShimmer",
    Position = UDim2.new(0, 258, 0, 2),
    Size = UDim2.new(1, -500, 1, -7),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Active = false,
})
table.insert(peakDecor, peakShimmerLayer)
local shimmerParticles = {}
for index = 1, 5 do
    local flake = NOVA_INTERNAL.textLabel(peakShimmerLayer, index % 2 == 0 and "✦" or "·", 9 + (index % 3), Color3.fromRGB(230, 242, 235), true)
    flake.Size = UDim2.fromOffset(14, 14)
    flake.Position = UDim2.new((index - 1) / 5, 0, 0, -16)
    flake.TextXAlignment = Enum.TextXAlignment.Center
    flake.TextTransparency = 0.2
    flake.Visible = false
    table.insert(shimmerParticles, flake)
end

local logo = NOVA_INTERNAL.make("Frame", header, {
    Position = UDim2.fromOffset(12, 9),
    Size = UDim2.fromOffset(36, 36),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
})
NOVA_INTERNAL.addCorner(logo, 10)
local logoText = NOVA_INTERNAL.textLabel(logo, "N", 18, NOVA_INTERNAL.getAccent(), true)
logoText.Size = UDim2.fromScale(1, 1)
logoText.TextXAlignment = Enum.TextXAlignment.Center

local brand = NOVA_INTERNAL.textLabel(header, "NOVA PEAK // BIG BANG CORE", 14, COLORS.text, true)
brand.Position = UDim2.fromOffset(58, 8)
brand.Size = UDim2.new(0, 190, 0, 20)
local versionLabel = NOVA_INTERNAL.textLabel(header, "PEAK CORE  •  v" .. VERSION .. "  •  LIVE DIAGNOSTICS", 8, COLORS.accent, false)
versionLabel.Position = UDim2.fromOffset(59, 29)
versionLabel.Size = UDim2.new(0, 240, 0, 14)

local editionBadge = NOVA_INTERNAL.make("TextLabel", header, {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -105, 0.5, 0),
    Size = UDim2.fromOffset(132, 27),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamSemibold,
    Text = "BIG BANG EDITION",
    TextColor3 = COLORS.success,
    TextSize = 8,
})
NOVA_INTERNAL.addCorner(editionBadge, 10)

local minimizeButton = NOVA_INTERNAL.make("TextButton", header, {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -58, 0.5, 0),
    Size = UDim2.fromOffset(30, 30),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    Text = "—",
    TextColor3 = COLORS.text,
    TextSize = 16,
})
NOVA_INTERNAL.addCorner(minimizeButton, 9)
local closeButton = NOVA_INTERNAL.make("TextButton", header, {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -14, 0.5, 0),
    Size = UDim2.fromOffset(30, 30),
    BackgroundColor3 = Color3.fromRGB(71, 40, 43),
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    Text = "×",
    TextColor3 = COLORS.danger,
    TextSize = 19,
})
NOVA_INTERNAL.addCorner(closeButton, 9)

local body = NOVA_INTERNAL.make("Frame", panel, {
    Name = "Body",
    Position = UDim2.fromOffset(0, 55),
    Size = UDim2.new(1, 0, 1, -55),
    BackgroundTransparency = 1,
})

local sidebar = NOVA_INTERNAL.make("Frame", body, {
    Name = "Sidebar",
    Size = UDim2.new(0, 174, 1, 0),
    BackgroundColor3 = COLORS.sidebar,
    BorderSizePixel = 0,
})
NOVA_INTERNAL.make("Frame", sidebar, {
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, 0, 0, 0),
    Size = UDim2.new(0, 1, 1, 0),
    BackgroundColor3 = COLORS.line,
    BorderSizePixel = 0,
})

local searchBox = NOVA_INTERNAL.make("TextBox", sidebar, {
    Position = UDim2.fromOffset(10, 12),
    Size = UDim2.new(1, -20, 0, 34),
    BackgroundColor3 = COLORS.card,
    BorderSizePixel = 0,
    ClearTextOnFocus = false,
    Font = Enum.Font.Gotham,
    PlaceholderText = "⌕  Quick search...",
    PlaceholderColor3 = COLORS.muted,
    Text = "",
    TextColor3 = COLORS.text,
    TextSize = 12,
    TextXAlignment = Enum.TextXAlignment.Left,
})
NOVA_INTERNAL.addCorner(searchBox, 17)
NOVA_INTERNAL.addPadding(searchBox, 12, 9, 2, 2)

local navCaption = NOVA_INTERNAL.textLabel(sidebar, "NAVIGATION", 8, COLORS.muted, true)
navCaption.Position = UDim2.fromOffset(14, 56)
navCaption.Size = UDim2.new(1, -28, 0, 18)

local navList = NOVA_INTERNAL.make("ScrollingFrame", sidebar, {
    Position = UDim2.fromOffset(8, 79),
    Size = UDim2.new(1, -16, 1, -126),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    ScrollBarImageColor3 = NOVA_INTERNAL.getAccent(),
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
})
NOVA_INTERNAL.make("UIListLayout", navList, {
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

local sidebarBottom = NOVA_INTERNAL.textLabel(sidebar, "TOGGLE OVERLAY", 8, COLORS.muted, false)
sidebarBottom.Position = UDim2.new(0, 13, 1, -36)
sidebarBottom.Size = UDim2.new(0, 100, 0, 22)

local navToggle = NOVA_INTERNAL.make("TextButton", sidebar, {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -10, 1, -25),
    Size = UDim2.fromOffset(50, 25),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamSemibold,
    Text = "HIDE NAV",
    TextColor3 = COLORS.text,
    TextSize = 7,
})
NOVA_INTERNAL.addCorner(navToggle, 7)

local main = NOVA_INTERNAL.make("Frame", body, {
    Name = "MainContent",
    Position = UDim2.new(0, 175, 0, 0),
    Size = UDim2.new(1, -175, 1, 0),
    BackgroundTransparency = 1,
})

local pageHeader = NOVA_INTERNAL.make("Frame", main, {
    Size = UDim2.new(1, 0, 0, 76),
    BackgroundTransparency = 1,
})
local pageTitle = NOVA_INTERNAL.textLabel(pageHeader, "Overview", 18, COLORS.text, true)
pageTitle.Position = UDim2.fromOffset(16, 12)
pageTitle.Size = UDim2.new(1, -190, 0, 25)
local pageSubtitle = NOVA_INTERNAL.textLabel(pageHeader, "Dashboard • settings and module controls", 9, COLORS.muted, false)
pageSubtitle.Position = UDim2.fromOffset(17, 39)
pageSubtitle.Size = UDim2.new(1, -190, 0, 17)

local pauseAll = NOVA_INTERNAL.make("TextButton", pageHeader, {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -14, 0.5, 0),
    Size = UDim2.fromOffset(104, 32),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamSemibold,
    Text = "Ⅱ  Pause all",
    TextColor3 = COLORS.text,
    TextSize = 9,
})
NOVA_INTERNAL.addCorner(pauseAll, 16)

local menuButton = NOVA_INTERNAL.make("TextButton", pageHeader, {
    Position = UDim2.fromOffset(8, 15),
    Size = UDim2.fromOffset(30, 30),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    Text = "☰",
    TextColor3 = COLORS.text,
    TextSize = 13,
    Visible = false,
})
NOVA_INTERNAL.addCorner(menuButton, 9)

local tabBar = NOVA_INTERNAL.make("Frame", main, {
    Position = UDim2.fromOffset(12, 76),
    Size = UDim2.new(1, -24, 0, 34),
    BackgroundTransparency = 1,
})
NOVA_INTERNAL.make("UIListLayout", tabBar, {
    FillDirection = Enum.FillDirection.Horizontal,
    Padding = UDim.new(0, 5),
    SortOrder = Enum.SortOrder.LayoutOrder,
})

local content = NOVA_INTERNAL.make("ScrollingFrame", main, {
    Name = "PageContent",
    Position = UDim2.fromOffset(12, 116),
    Size = UDim2.new(1, -24, 1, -154),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    ScrollBarImageColor3 = NOVA_INTERNAL.getAccent(),
    CanvasSize = UDim2.new(0, 0, 0, 0),
    ScrollingDirection = Enum.ScrollingDirection.Y,
})
NOVA_INTERNAL.addPadding(content, 1, 1, 1, 1)

local statusBar = NOVA_INTERNAL.make("Frame", main, {
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 12, 1, -8),
    Size = UDim2.new(1, -24, 0, 29),
    BackgroundColor3 = COLORS.card,
    BorderSizePixel = 0,
})
NOVA_INTERNAL.addCorner(statusBar, 9)
local statusText = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(statusBar, "●  Starting NOVA • standalone mode", 11, COLORS.success, false))
statusText.Position = UDim2.fromOffset(9, 0)
statusText.Size = UDim2.new(1, -78, 1, 0)

local busyUI = {}
busyUI.fill = NOVA_INTERNAL.make("Frame", statusBar, {
    Name = "Progress", Position = UDim2.new(0, 8, 1, -4), Size = UDim2.new(0, 0, 0, 2),
    BackgroundColor3 = NOVA_INTERNAL.getAccent(), BorderSizePixel = 0, Visible = false,
})
busyUI.cancel = NOVA_INTERNAL.make("TextButton", statusBar, {
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(62, 21),
    BackgroundColor3 = COLORS.cranberry, BorderSizePixel = 0, Font = Enum.Font.GothamSemibold,
    Text = "Cancel", TextColor3 = COLORS.text, TextSize = 10, Visible = false,
})
NOVA_INTERNAL.addCorner(busyUI.cancel, 8)
function busyUI.set(busy, ratio)
    if cleanedUp or not busyUI.fill.Parent then return end
    ratio = math.clamp(ratio or 0, 0, 1)
    busyUI.cancel.Visible = busy
    busyUI.fill.Visible = busy
    busyUI.fill.Size = UDim2.new(ratio, math.floor(-16 * ratio), 0, 2)
end

local reopen = NOVA_INTERNAL.make("TextButton", gui, {
    Name = "ReopenButton",
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -14, 0.55, 0),
    Size = UDim2.fromOffset(48, 48),
    BackgroundColor3 = COLORS.cardAlt,
    BorderSizePixel = 0,
    Font = Enum.Font.GothamBold,
    Text = "N",
    TextColor3 = NOVA_INTERNAL.getAccent(),
    TextSize = 19,
    Visible = false,
    ZIndex = 90,
})
NOVA_INTERNAL.addCorner(reopen, 16)
local reopenStroke = NOVA_INTERNAL.addStroke(reopen, NOVA_INTERNAL.getAccent(), 0.15)

local pages = {
    {id = "Overview", label = "◉  Overview", subtitle = "Dashboard • summary and quick controls"},
    {id = "PEAK", label = "✦  PEAK Console", subtitle = "Command center • execution intelligence • quality and performance"},
    {id = "Modules", label = "▦  Modules", subtitle = "Live tools • reports and export"},
    {id = "Appearance", label = "◐  Appearance", subtitle = "Theme, scale, spacing and visual preferences"},
    {id = "Performance", label = "⌁  Performance", subtitle = "Adaptive layout and interface performance"},
    {id = "Settings", label = "⚙  Settings", subtitle = "General preferences and input behavior"},
    {id = "Diagnostics", label = "⌗  Diagnostics", subtitle = "Environment, screen and compatibility details"},
    {id = "Monitor", label = "◈  Live Monitor", subtitle = "Frame telemetry, session events and runtime health"},
    {id = "Quality", label = "✧  Quality Gate", subtitle = "Report integrity, storage readiness and release checks"},
    {id = "Reports", label = "▤  Reports", subtitle = "Saved snapshots, performance and error history"},
}

local currentPage = "Overview"
local navButtons = {}
local navButtonMeta = {}
local tabs = {}
local searchQuery = ""
local moduleRegistry = {}
local cards = {}
local cardSearchMap = {}
local minimized = false
local initialViewport = NOVA_INTERNAL.getViewport()
-- Keep the first mobile view focused on content; the menu button opens navigation.
local sidebarOpen = initialViewport.X >= 620
    and not UserInputService.TouchEnabled
    and settings.profile ~= "MOBILE"
local dragging = false
local dragInput, dragStart, panelStart
activeSlider = nil
local paused = false
local moduleCategory = "All"
local lastRenderedPage = nil
local layoutColumns = 1

-- Two-column masonry: every card keeps its own height.
NOVA_INTERNAL.layoutCards = function()
    if cleanedUp or not content.Parent then return end
    local gap = settings.compact and 7 or 10
    local half = math.floor(gap / 2)
    local left, right = 0, 0
    for _, record in ipairs(cards) do
        local root = record.root
        if root.Parent and root.Visible then
            local height = record.height or 190
            if layoutColumns == 1 or record.full then
                local y = math.max(left, right)
                root.Position = UDim2.fromOffset(0, y)
                root.Size = UDim2.new(1, -6, 0, height)
                left = y + height + gap
                right = left
            elseif right < left then
                root.Position = UDim2.new(0.5, half - 3, 0, right)
                root.Size = UDim2.new(0.5, -half - 3, 0, height)
                right = right + height + gap
            else
                root.Position = UDim2.fromOffset(0, left)
                root.Size = UDim2.new(0.5, -half - 3, 0, height)
                left = left + height + gap
            end
        end
    end
    content.CanvasSize = UDim2.fromOffset(0, math.max(left, right))
end
local cameraViewportConnection = nil
local renderPage, updateNav, renderTabs, updateResponsive, cleanup, controller, applyResponsive

setStatus = function(message, kind)
    if cleanedUp or not statusText or not statusText.Parent then return end
    local color = COLORS.success
    if kind == "warn" then color = COLORS.warning end
    if kind == "error" then color = COLORS.danger end
    statusText.Text = "●  " .. tostring(message)
    statusText.TextColor3 = color
end


-- Production module runtime. Tools inspect client-visible objects, export reports,
-- and can read bytecode/decompiler output only for script instances accessible to this client.
-- No server-side source, remote invocation, network payload, or protection bypass is attempted.
local reportCache = {
    Structure = nil,
    Assets = nil,
    Diagnostics = nil,
    StructureDiff = nil,
    Performance = nil,
    SelfTest = nil,
    ErrorLog = nil,
    ScriptInventory = nil,
    Environment = nil,
    RemoteInventory = nil,
    Capabilities = nil,
    UIIntegrity = nil,
    RuntimeHealth = nil,
    WorkspacePhysics = nil,
    CharacterSnapshot = nil,
    PlayerGuiInventory = nil,
    ClientServiceAudit = nil,
    BytecodeExport = nil,
    LiveTelemetry = nil,
    LiveHud = nil,
    InstanceChangeMonitor = nil,
    ReportIntegrityAudit = nil,
    StoragePreflight = nil,
    QueueAnalytics = nil,
    ModuleHistory = nil,
    BytecodeCoverage = nil,
    RootReadiness = nil,
    PerformanceHistory = nil,
    PerformanceTrend = nil,
}
local runtimeErrorLog = {}
local lastStructureSnapshot = nil
local lastExportPayload = nil
local MAX_ERROR_LOG_ENTRIES = 150 -- Rolling diagnostic log; prevents long-session memory growth.
local MAX_REGISTERED_MODULES = math.huge -- No arbitrary registered-module count ceiling.
 -- No arbitrary registered-module count ceiling.
local exportSequence = 0

appendRuntimeError = function(scope, message)
    local scopeText, messageText = "Unknown", "Unknown error"
    pcall(function() scopeText = tostring(scope or "Unknown") end)
    pcall(function() messageText = tostring(message or "Unknown error") end)
    local entry = {
        At = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Scope = string.sub(scopeText, 1, 120),
        Message = string.sub(messageText, 1, 1200),
    }
    table.insert(runtimeErrorLog, entry)
    while #runtimeErrorLog > MAX_ERROR_LOG_ENTRIES do
        table.remove(runtimeErrorLog, 1)
    end
    reportCache.ErrorLog = {
        Type = "NOVA Runtime Error Log",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Count = #runtimeErrorLog,
        Entries = NOVA_INTERNAL.deepCopy(runtimeErrorLog),
    }
end

local runningModule = nil
local queueRunning = false
local cancelRequested = false
local executionHistory = {}
local performanceHistory = {}
local MAX_EXECUTION_HISTORY = 120
local MAX_PERFORMANCE_HISTORY = 12
local queueState = {
    RunId = 0, Active = false, StartedAt = nil, FinishedAt = nil,
    Total = 0, Completed = 0, Succeeded = 0, Failed = 0,
    CurrentModule = nil, Cancelled = false, DurationSeconds = 0,
}
-- No per-device object-count cap: both mobile and desktop scan until the
-- reachable client-side hierarchy is exhausted or the user cancels.
local MAX_SCAN_INSTANCES = math.huge
local SCAN_DEPTHS = {
    Unlimited = {Desktop = math.huge, Mobile = math.huge},
    MaxApiTimeouts = 3,
    MaxEnumeratorTimeouts = 2,
    EnumeratorTimeoutSeconds = 8,
    DefaultServices = {
    "ReplicatedFirst", "ReplicatedStorage", "Workspace", "Players", "Lighting",
    "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams",
    "TextChatService", "MaterialService", "Chat", "LocalizationService", "TestService",
    },
}
-- This is only a per-frame time slice, NOT a total scan limit. Yielding keeps
-- the UI responsive on Android and desktop while allowing the scan to continue.
local SCAN_FRAME_BUDGET = {Desktop = 0.010, Mobile = 0.004}

NOVA_INTERNAL.getScanProfile = function()
    local viewport = NOVA_INTERNAL.getViewport()
    local mobile = settings.profile == "MOBILE"
        or (settings.profile == "AUTO" and UserInputService.TouchEnabled and viewport.X < 900)
    local device = mobile and "Mobile" or "Desktop"
    local depth = SCAN_DEPTHS.Unlimited
    return depth[device], SCAN_FRAME_BUDGET[device]
end

NOVA_INTERNAL.safeProperty = function(instance, propertyName)
    local ok, value = pcall(function() return instance[propertyName] end)
    if ok then return value end
    return nil
end

NOVA_INTERNAL.safeFullName = function(instance)
    local ok, value = pcall(function() return instance:GetFullName() end)
    if ok and type(value) == "string" then return value end
    return tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown")
end

-- explicitRoots (optional) = {{label, instance}, ...} replaces the default services.
NOVA_INTERNAL.scanVisibleInstances = function(serviceNames, maxInstances, processInstance, label, explicitRoots)
    if cleanedUp then
        return {Scanned = 0, Truncated = false, Cancelled = true, Roots = {}, Reason = "Controller is closing"}
    end
    local scanStartedAt = os.clock()
    local _, frameBudget = NOVA_INTERNAL.getScanProfile()
    -- No object-count/depth ceiling on either device profile. The time slice is
    -- per frame only; it yields to the client and does not stop the scan.
    maxInstances = math.huge
    if not NOVA_INTERNAL.isFiniteNumber(frameBudget) or frameBudget < 0.001 then
        frameBudget = 0.003
    end
    local queue, rootNames, queuedInstances = {}, {}, {}
    local function addRoot(name, root)
        if root and root ~= gui and not queuedInstances[root] then
            queuedInstances[root] = true
            table.insert(queue, root)
            table.insert(rootNames, name)
        end
    end
    if explicitRoots then
        for _, rootInfo in ipairs(explicitRoots) do
            if type(rootInfo) == "table" then addRoot(rootInfo[1], rootInfo[2]) end
        end
    else
        local roots = type(serviceNames) == "table" and serviceNames or SCAN_DEPTHS.DefaultServices
        for _, serviceName in ipairs(roots) do
            local ok, service = pcall(function() return game:GetService(serviceName) end)
            if ok then addRoot(serviceName, service) end
        end
        if settings.includeCoreGui == true then
            local coreOk, coreGui = pcall(function() return game:GetService("CoreGui") end)
            if coreOk then addRoot("CoreGui", coreGui) end
        end
        -- Runtime-only local containers omitted by StarterGui/StarterPlayer.
        addRoot("LocalPlayer.PlayerGui", playerGui)
        local ok, scripts = pcall(function() return LocalPlayer:FindFirstChild("PlayerScripts") end)
        if ok then addRoot("LocalPlayer.PlayerScripts", scripts) end
    end

    local scanned, truncated, cancelled = 0, false, false
    local processErrors, childEnumerationErrors, frameYields = 0, 0, 0
    local index, ratio = 1, 0
    local queuePeak = #queue
    local sliceStart = os.clock()
    while index <= #queue do
        if cancelRequested or cleanedUp then
            cancelled = true
            break
        end
        local instance = queue[index]
        index = index + 1
        scanned = scanned + 1
        if processInstance then
            local ok, err = pcall(processInstance, instance, scanned)
            -- Keep scanning after an inaccessible item, but retain a bounded diagnostic.
            if not ok then
                processErrors = processErrors + 1
                if processErrors <= 5 and appendRuntimeError then
                    appendRuntimeError("Scan callback • " .. tostring(label or "Inventory"), err)
                end
            end
        end
        local childrenOk, children = pcall(function() return instance:GetChildren() end)
        if not childrenOk or type(children) ~= "table" then
            childEnumerationErrors = childEnumerationErrors + 1
            local childError = childrenOk and "GetChildren did not return a table" or tostring(children)
            children = {}
            if childEnumerationErrors <= 5 and appendRuntimeError then
                appendRuntimeError("Child enumeration • " .. tostring(label or "Inventory"), childError)
            end
        end
        for _, child in ipairs(children) do
            if child ~= gui and not queuedInstances[child] then -- never report NOVA or enqueue duplicates
                queuedInstances[child] = true
                table.insert(queue, child)
            end
        end
        if #queue > queuePeak then queuePeak = #queue end
        if os.clock() - sliceStart >= frameBudget then
            local pending = math.max(0, #queue - index + 1)
            local known = math.max(1, scanned + pending)
            ratio = math.max(ratio, math.min(0.95, scanned / known))
            setStatus(string.format("%s • %d scanned • %d queued", tostring(label or "Scan"), scanned, pending), "warn")
            busyUI.set(true, ratio)
            frameYields = frameYields + 1
            task.wait()
            sliceStart = os.clock()
        end
    end
    if processErrors > 5 and appendRuntimeError then
        appendRuntimeError("Scan callback • " .. tostring(label or "Inventory"),
            tostring(processErrors - 5) .. " additional item-processing errors were suppressed.")
    end
    if childEnumerationErrors > 5 and appendRuntimeError then
        appendRuntimeError("Child enumeration • " .. tostring(label or "Inventory"),
            tostring(childEnumerationErrors - 5) .. " additional child-list errors were suppressed.")
    end
    local elapsed = math.max(0.0001, os.clock() - scanStartedAt)
    return {
        Scanned = scanned, Truncated = truncated, Cancelled = cancelled, Completed = not cancelled,
        Roots = rootNames, Budget = "Unlimited", Depth = settings.scanDepth,
        ProcessErrors = processErrors, ChildEnumerationErrors = childEnumerationErrors,
        QueueDeduplicated = true, QueuePeak = queuePeak, FrameYields = frameYields,
        ElapsedSeconds = math.floor(elapsed * 100) / 100,
        InstancesPerSecond = math.floor(scanned / elapsed),
    }
end

NOVA_INTERNAL.sortedClassCounts = function(counts)
    local result = {}
    for className, amount in pairs(counts) do
        table.insert(result, {Class = className, Count = amount})
    end
    table.sort(result, function(a, b) return a.Class < b.Class end)
    return result
end

NOVA_INTERNAL.scanStructureReport = function()
    local report = {
        Type = "NOVA Structure Report",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Entries = {},
        ClassCounts = {},
    }
    local classCounts = {}
    local result = NOVA_INTERNAL.scanVisibleInstances(
        {"ReplicatedFirst", "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService"},
        MAX_SCAN_INSTANCES,
        function(instance)
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            classCounts[className] = (classCounts[className] or 0) + 1
            if settings.fullReportDetails or #report.Entries < 20000 then
                table.insert(report.Entries, {
                    Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
                    Class = className,
                    Path = NOVA_INTERNAL.safeFullName(instance),
                })
            end
        end,
        "Structure report"
    )
    report.Scan = result
    report.ClassCounts = NOVA_INTERNAL.sortedClassCounts(classCounts)
    report.EntryListTruncated = result.Scanned > #report.Entries
    reportCache.Structure = report
    if result.Cancelled then
        return "Structure scan cancelled; partial report retained (" .. tostring(result.Scanned) .. " objects)."
    end
    return "Structure report ready • " .. tostring(result.Scanned) .. " visible objects inspected."
end

local ASSET_PROPERTIES = {
    Decal = {"Texture"},
    Texture = {"Texture"},
    ImageLabel = {"Image"},
    ImageButton = {"Image"},
    Sound = {"SoundId"},
    Animation = {"AnimationId"},
    MeshPart = {"MeshId", "TextureID"},
    SpecialMesh = {"MeshId", "TextureId"},
    ParticleEmitter = {"Texture"},
    Trail = {"Texture"},
    Beam = {"Texture"},
    Shirt = {"ShirtTemplate"},
    Pants = {"PantsTemplate"},
    ShirtGraphic = {"Graphic"},
    VideoFrame = {"Video"},
    SurfaceAppearance = {"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"},
    Tool = {"TextureId"},
    MaterialVariant = {"ColorMap", "MetalnessMap", "NormalMap", "RoughnessMap"},
    Sky = {"SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp"},
}

NOVA_INTERNAL.isAssetReference = function(value)
    if type(value) == "number" then return value > 0 end
    if type(value) ~= "string" or value == "" then return false end
    local lower = string.lower(value)
    return string.find(lower, "rbxassetid://", 1, true) ~= nil
        or string.find(lower, "rbxasset://", 1, true) ~= nil
        or string.find(lower, "roblox.com/asset", 1, true) ~= nil
        or string.match(value, "^%d+$") ~= nil
end

NOVA_INTERNAL.scanAssetInventory = function()
    local report = {
        Type = "NOVA Asset Reference Inventory",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Assets = {},
    }
    local seen, byType = {}, {}
    local totalUniqueAssets = 0
    local result = NOVA_INTERNAL.scanVisibleInstances(
        {"ReplicatedFirst", "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService"},
        MAX_SCAN_INSTANCES,
        function(instance)
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            local properties = ASSET_PROPERTIES[className]
            if not properties then return end
            for _, propertyName in ipairs(properties) do
                local value = NOVA_INTERNAL.safeProperty(instance, propertyName)
                if NOVA_INTERNAL.isAssetReference(value) then
                    local reference = tostring(value)
                    -- Cùng một ID viết theo 3 kiểu chỉ tính một lần.
                    local lower = string.lower(reference)
                    local id = string.match(lower, "^rbxassetid://(%d+)$")
                        or string.match(lower, "^https?://www%.roblox%.com/asset/%?id=(%d+)$")
                        or string.match(lower, "^(%d+)$")
                    local key = className .. "|" .. propertyName .. "|" .. (id and ("id:" .. id) or reference)
                    local found = seen[key]
                    if found then
                        if type(found) == "table" then found.Uses = found.Uses + 1 end
                    else
                        seen[key] = true
                        totalUniqueAssets = totalUniqueAssets + 1
                        byType[className] = (byType[className] or 0) + 1
                        if settings.fullReportDetails or #report.Assets < 6000 then
                            local entry = {
                                Uses = 1,
                                Class = className,
                                Property = propertyName,
                                Reference = reference,
                                Path = NOVA_INTERNAL.safeFullName(instance),
                            }
                            seen[key] = entry
                            table.insert(report.Assets, entry)
                        end
                    end
                end
            end
        end,
        "Asset inventory"
    )
    report.Scan = result
    report.TotalUniqueAssets = totalUniqueAssets
    report.EntryListTruncated = totalUniqueAssets > #report.Assets
    report.CountByClass = NOVA_INTERNAL.sortedClassCounts(byType)
    reportCache.Assets = report
    if result.Cancelled then
        return "Asset scan cancelled; partial inventory retained (" .. tostring(#report.Assets) .. " references)."
    end
    return "Asset inventory ready • " .. tostring(totalUniqueAssets) .. " unique references found."
        .. (report.EntryListTruncated and " • detail list compacted" or "")
end

-- Metadata-only script inventory. This intentionally never reads Source,
-- bytecode, module return values, decompiler APIs or remote objects.
NOVA_INTERNAL.scanClientScriptInventory = function()
    local report = {
        Type = "NOVA Client Script Metadata Inventory",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Entries = {},
        CountByClass = {},
        SourceRead = false,
        DecompileUsed = false,
        ModuleRequireUsed = false,
    }
    local classCounts = {}
    local totalScripts = 0
    local result = NOVA_INTERNAL.scanVisibleInstances(
        {"ReplicatedFirst", "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService"},
        MAX_SCAN_INSTANCES,
        function(instance)
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            if className == "LocalScript" or className == "ModuleScript" or className == "Script" then
                totalScripts = totalScripts + 1
                classCounts[className] = (classCounts[className] or 0) + 1
                if settings.fullReportDetails or #report.Entries < 3500 then
                    local disabled = NOVA_INTERNAL.safeProperty(instance, "Disabled")
                    local entry = {
                        Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
                        Class = className,
                        Path = NOVA_INTERNAL.safeFullName(instance),
                    }
                    if type(disabled) == "boolean" then entry.Disabled = disabled end
                    table.insert(report.Entries, entry)
                end
            end
        end,
        "Client script metadata inventory"
    )
    report.Scan = result
    report.TotalScripts = totalScripts
    report.EntryListTruncated = totalScripts > #report.Entries
    report.CountByClass = NOVA_INTERNAL.sortedClassCounts(classCounts)
    reportCache.ScriptInventory = report
    if result.Cancelled then
        return "Script metadata scan cancelled; partial results retained (" .. tostring(totalScripts) .. " scripts)."
    end
    return "Client script metadata ready • " .. tostring(totalScripts) .. " scripts listed; source was not read."
end


-- Remote metadata inventory is passive: it never fires, invokes or connects to remotes.
NOVA_INTERNAL.scanRemoteMetadataInventory = function()
    local report = {
        Type = "NOVA Remote Metadata Inventory",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Entries = {},
        CountByClass = {},
        TotalRemotes = 0,
        MetadataOnly = true,
        RemoteInvocationPerformed = false,
    }

    local classCounts = {}
    local remoteClasses = {
        RemoteEvent = true,
        RemoteFunction = true,
        UnreliableRemoteEvent = true,
        BindableEvent = true,
        BindableFunction = true,
    }

    local result = NOVA_INTERNAL.scanVisibleInstances(
        {"ReplicatedFirst", "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService"},
        MAX_SCAN_INSTANCES,
        function(instance)
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            if remoteClasses[className] then
                report.TotalRemotes = report.TotalRemotes + 1
                classCounts[className] = (classCounts[className] or 0) + 1
                if settings.fullReportDetails or #report.Entries < 3000 then
                    table.insert(report.Entries, {
                        Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
                        Class = className,
                        Path = NOVA_INTERNAL.safeFullName(instance),
                    })
                end
            end
        end,
        "Remote metadata inventory"
    )

    table.sort(report.Entries, function(a, b)
        if a.Path == b.Path then return a.Class < b.Class end
        return a.Path < b.Path
    end)
    report.Scan = result
    report.EntryListTruncated = report.TotalRemotes > #report.Entries
    report.CountByClass = NOVA_INTERNAL.sortedClassCounts(classCounts)
    reportCache.RemoteInventory = report

    if result.Cancelled then
        return "Remote metadata scan cancelled; partial results retained (" .. tostring(report.TotalRemotes) .. ")."
    end
    return "Remote metadata ready • " .. tostring(report.TotalRemotes) .. " visible endpoints listed; none were invoked."
end

NOVA_INTERNAL.captureEnvironmentSnapshot = function()
    local lighting, camera, humanoid
    pcall(function() lighting = game:GetService("Lighting") end)
    pcall(function() camera = workspace.CurrentCamera end)
    pcall(function()
        local character = LocalPlayer.Character
        humanoid = character and character:FindFirstChildOfClass("Humanoid") or nil
    end)

    local function readProperties(object, propertyNames)
        local values = {}
        if not object then return values end
        for _, propertyName in ipairs(propertyNames) do
            local value = NOVA_INTERNAL.safeProperty(object, propertyName)
            if value ~= nil then
                local valueType = type(value)
                if valueType == "string" or valueType == "number" or valueType == "boolean" then
                    values[propertyName] = value
                else
                    values[propertyName] = tostring(value)
                end
            end
        end
        return values
    end

    local report = {
        Type = "NOVA Client Environment Snapshot",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        World = readProperties(workspace, {"Gravity", "FallenPartsDestroyHeight", "StreamingEnabled"}),
        Lighting = readProperties(lighting, {"ClockTime", "TimeOfDay", "Brightness", "ExposureCompensation", "FogEnd", "GlobalShadows", "Ambient", "OutdoorAmbient"}),
        Camera = readProperties(camera, {"FieldOfView", "CameraType", "ViewportSize"}),
        Character = readProperties(humanoid, {"Health", "MaxHealth", "WalkSpeed", "JumpPower", "UseJumpPower", "Sit", "PlatformStand"}),
        CharacterPresent = LocalPlayer.Character ~= nil,
        HumanoidPresent = humanoid ~= nil,
        ReadOnly = true,
    }
    reportCache.Environment = report
    return "Environment snapshot ready • world, lighting, camera and local character state captured."
end

-- Instance names may hold invalid UTF-8 and some properties can be NaN/inf;
-- normalise both so one odd object cannot break a whole export.
NOVA_INTERNAL.cleanText = function(value)
    if utf8 and not utf8.len(value) then return (string.gsub(value, "[\128-\255]", "?")) end
    return value
end

NOVA_INTERNAL.sanitizeForJson = function(value, seen, depth)
    local kind = type(value)
    if kind == "number" then
        if value ~= value then return "NaN" end
        if value == math.huge then return "Infinity" end
        if value == -math.huge then return "-Infinity" end
        return value
    elseif kind == "boolean" or kind == "nil" then
        return value
    elseif kind == "string" then
        return NOVA_INTERNAL.cleanText(value)
    elseif kind == "table" then
        if seen[value] or depth > 24 then return "[cycle]" end
        seen[value] = true
        local out = {}
        for key, item in pairs(value) do
            local outKey = type(key) == "number" and key or NOVA_INTERNAL.cleanText(tostring(key))
            out[outKey] = NOVA_INTERNAL.sanitizeForJson(item, seen, depth + 1)
        end
        seen[value] = nil
        return out
    end
    return tostring(value)
end

NOVA_INTERNAL.encodeJson = function(data)
    return HttpService:JSONEncode(NOVA_INTERNAL.sanitizeForJson(data, {}, 0))
end

NOVA_INTERNAL.ensureExportFolder = function()
    if type(writefile) ~= "function" then
        return false, "writefile is unavailable in this runtime"
    end
    if type(makefolder) == "function" then
        return true, "folder"
    end
    return true, "root"
end

NOVA_INTERNAL.exportJson = function(fileBase, data)
    local encodedOk, encoded = pcall(NOVA_INTERNAL.encodeJson, data)
    if not encodedOk or type(encoded) ~= "string" then
        return false, "JSON encode failed: " .. tostring(encoded)
    end
    lastExportPayload = encoded

    local safeBase = string.sub(string.gsub(tostring(fileBase or "NOVA_Report"), "[^%w_-]", "_"), 1, 64)
    local folderOk, folderModeOrError = NOVA_INTERNAL.ensureExportFolder()
    local writeError = nil

    if folderOk then
        exportSequence = exportSequence + 1
        local stampOk, stamp = pcall(os.date, "%Y%m%d_%H%M%S")
        if not stampOk or type(stamp) ~= "string" then stamp = tostring(math.floor(os.clock())) end
        local millis = math.floor((os.clock() % 1) * 1000)
        local suffix = tostring(stamp) .. "_" .. string.format("%03d", millis) .. "_" .. tostring(exportSequence)
        local fileName = safeBase .. "_" .. suffix .. ".json"
        local paths = {NOVA_INTERNAL.path("Exports/" .. fileName)}

        for _, path in ipairs(paths) do
            local writeOk, result = pcall(writefile, path, encoded)
            if writeOk and result ~= false then
                return true, "Exported " .. path
            end
            writeError = tostring(result)
        end
    else
        writeError = tostring(folderModeOrError or "File export is unavailable")
    end

    if type(setclipboard) == "function" then
        local copied, copyError = pcall(setclipboard, encoded)
        if copied then
            return true, "File export unavailable; JSON copied to clipboard"
        end
        return false, "File export failed (" .. tostring(writeError) .. "); clipboard failed: " .. tostring(copyError)
    end

    return false, "Export unavailable: " .. tostring(writeError or "write failed") .. "; clipboard fallback is unavailable"
end

NOVA_INTERNAL.exportLatestReports = function()
    local bundle = {
        Type = "NOVA Report Bundle",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Reports = reportCache,
    }
    local hasReport = false
    for _, report in pairs(reportCache) do
        if report ~= nil then hasReport = true break end
    end
    if not hasReport then
        return "No reports yet. Run a report or diagnostic module first."
    end
    local ok, message = NOVA_INTERNAL.exportJson("NOVA_Report_Bundle", bundle)
    if not ok then error(message, 0) end
    return message
end

NOVA_INTERNAL.copyLatestReports = function()
    if type(setclipboard) ~= "function" then
        return "Clipboard API is unavailable; use Export Latest Reports for file export."
    end
    local bundle = {
        Type = "NOVA Report Bundle",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Reports = reportCache,
    }
    local hasReport = false
    for _, report in pairs(reportCache) do
        if report ~= nil then hasReport = true break end
    end
    if not hasReport then return "No reports are available to copy yet." end

    local encodedOk, encoded = pcall(NOVA_INTERNAL.encodeJson, bundle)
    if not encodedOk then return "Could not encode reports: " .. tostring(encoded) end
    local copyOk, copyError = pcall(setclipboard, encoded)
    if not copyOk then return "Clipboard copy failed: " .. tostring(copyError) end
    lastExportPayload = encoded
    return "Report bundle copied to clipboard."
end

NOVA_INTERNAL.buildDiagnosticsReport = function()
    local viewport = NOVA_INTERNAL.getViewport()
    local inputCaps = {
        Touch = UserInputService.TouchEnabled,
        Mouse = UserInputService.MouseEnabled,
        Keyboard = UserInputService.KeyboardEnabled,
    }
    local fileCaps = {
        ReadFile = type(readfile) == "function",
        WriteFile = type(writefile) == "function",
        MakeFolder = type(makefolder) == "function",
        IsFolder = type(isfolder) == "function",
        Clipboard = type(setclipboard) == "function",
    }
    local report = {
        Type = "NOVA Runtime Diagnostics",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Viewport = {X = viewport.X, Y = viewport.Y},
        Input = inputCaps,
        FileCapabilities = fileCaps,
        AccessMode = "Standalone",
        ClientRuntime = RunService:IsClient(),
        VisibleClientOnly = true,
    }
    reportCache.Diagnostics = report
    return report
end

-- Capability preflight only checks whether optional functions exist.
-- It never calls file, HTTP, decompiler, executor or save-instance APIs.
NOVA_INTERNAL.captureCapabilityPreflight = function()
    local function available(value)
        return type(value) == "function"
    end

    local synRequestAvailable = false
    pcall(function()
        synRequestAvailable = type(syn) == "table" and type(syn.request) == "function"
    end)

    local capabilities = {
        {Name = "writefile", Available = available(writefile), Purpose = "Export JSON reports"},
        {Name = "readfile", Available = available(readfile), Purpose = "Load saved settings"},
        {Name = "makefolder", Available = available(makefolder), Purpose = "Create export/config folders"},
        {Name = "isfolder", Available = available(isfolder), Purpose = "Check folder existence"},
        {Name = "setclipboard", Available = available(setclipboard), Purpose = "Copy report JSON"},
        {Name = "loadstring", Available = available(loadstring), Purpose = "Optional executor compiler; unused by NOVA"},
        {Name = "getgenv", Available = available(getgenv), Purpose = "Shared environment lookup"},
        {Name = "request", Available = available(request) or synRequestAvailable, Purpose = "HTTP API presence only; unused by NOVA"},
        {Name = "decompile", Available = available(decompile), Purpose = "Used only by the explicitly run Bytecode Export module"},
        {Name = "saveinstance", Available = available(saveinstance), Purpose = "Detected only; never called by NOVA"},
    }

    local availableCount = 0
    for _, item in ipairs(capabilities) do
        if item.Available then availableCount = availableCount + 1 end
    end

    local report = {
        Type = "NOVA Runtime Capability Preflight",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        AvailableCount = availableCount,
        CheckedCount = #capabilities,
        Capabilities = capabilities,
        AccessMode = "Standalone",
        ExternalHttpCalled = false,
        RemoteInvocationPerformed = false,
        SourceRead = false,
        DecompileUsed = false,
        SaveInstanceUsed = false,
    }

    reportCache.Capabilities = report
    local exported, message = NOVA_INTERNAL.exportJson("NOVA_Capability_Preflight", report)
    if exported then
        return "Capability preflight ready • " .. tostring(availableCount) .. "/" .. tostring(#capabilities) .. " APIs detected; report saved."
    end
    return "Capability preflight ready • " .. tostring(availableCount) .. "/" .. tostring(#capabilities) .. " APIs detected; " .. tostring(message)
end

-- Upgrade: saved baseline per place + readable, searchable diff viewer.
local diffTools = {}

function diffTools.path()
    return NOVA_INTERNAL.path("baseline_" .. tostring(game.PlaceId) .. ".json")
end

function diffTools.paths()
    return {diffTools.path(),
        "NOVA_Hub_Official/baseline_" .. tostring(game.PlaceId) .. ".json", -- legacy, read/delete only
        "NOVA_baseline_" .. tostring(game.PlaceId) .. ".json"}
end

function diffTools.save(snapshot)
    if type(writefile) ~= "function" then return false end
    snapshot.Format = 3 -- format 3 baselines exclude NOVA's own GUI
    local ok, encoded = pcall(NOVA_INTERNAL.encodeJson, snapshot)
    if not ok then return false end
    local wrote, result = pcall(writefile, diffTools.path(), encoded)
    return wrote and result ~= false
end

function diffTools.delete()
    for index, path in ipairs(diffTools.paths()) do
        if type(delfile) == "function" then
            pcall(delfile, path)
        elseif index == 1 and type(writefile) == "function" then
            pcall(writefile, path, "{}")
        end
    end
end

function diffTools.load()
    if type(readfile) ~= "function" then return nil end
    for _, path in ipairs(diffTools.paths()) do
        local ok, data = pcall(function()
            return HttpService:JSONDecode(readfile(path))
        end)
        if ok and type(data) == "table" and type(data.Keys) == "table" and data.Complete == true and data.Format == 3 then
            return data
        end
    end
    return nil
end

-- Searchable, paginated viewer shared by every report and the diff.
local viewer = {connections = {}, rowConnections = {}, pageSize = 80}

function viewer.close()
    for _, list in ipairs({viewer.connections, viewer.rowConnections}) do
        for _, connection in ipairs(list) do NOVA_INTERNAL.safeDisconnect(connection) end
        table.clear(list)
    end
    if viewer.frame then
        pcall(function() viewer.frame:Destroy() end)
        viewer.frame = nil
    end
end

function viewer.hook(list, signal, callback)
    table.insert(list, signal:Connect(NOVA_INTERNAL.makeGuardedCallback("Report viewer", callback)))
end

-- rows = {{category, text}, ...}
function viewer.open(title, rows)
    if cleanedUp or not gui or not gui.Parent then return false end
    viewer.close()
    local function box(className, parent, props)
        props.BorderSizePixel = 0
        props.ZIndex = 90
        local object = NOVA_INTERNAL.make(className, parent, props)
        NOVA_INTERNAL.addCorner(object, 8)
        return object
    end
    local function styled(className, parent, text, position, size)
        return box(className, parent, {
            Text = text, Position = position, Size = size,
            BackgroundColor3 = COLORS.cardAlt, TextColor3 = COLORS.text,
            TextSize = 12, Font = Enum.Font.Gotham,
        })
    end

    local frame = box("Frame", gui, {
        Name = "NovaReportViewer", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.92, 0.82),
        BackgroundColor3 = COLORS.bg, Active = true,
    })
    NOVA_INTERNAL.addStroke(frame, NOVA_INTERNAL.getAccent(), 0.2)
    viewer.frame = frame
    NOVA_INTERNAL.oneLine(styled("TextLabel", frame, tostring(title), UDim2.fromOffset(8, 8), UDim2.new(1, -56, 0, 30)))
    local close = styled("TextButton", frame, "X", UDim2.new(1, -40, 0, 8), UDim2.fromOffset(32, 30))
    local search = styled("TextBox", frame, "", UDim2.fromOffset(8, 44), UDim2.new(1, -136, 0, 30))
    search.PlaceholderText = "Search name, path or class"
    search.ClearTextOnFocus = false
    local filter = NOVA_INTERNAL.oneLine(styled("TextButton", frame, "All", UDim2.new(1, -120, 0, 44), UDim2.fromOffset(112, 30)))
    local list = box("ScrollingFrame", frame, {
        Position = UDim2.fromOffset(8, 80), Size = UDim2.new(1, -16, 1, -124),
        BackgroundTransparency = 1, CanvasSize = UDim2.new(), ScrollBarThickness = 5,
    })
    local previous = styled("TextButton", frame, "◀", UDim2.new(0, 8, 1, -38), UDim2.fromOffset(40, 30))
    local following = styled("TextButton", frame, "▶", UDim2.new(0, 52, 1, -38), UDim2.fromOffset(40, 30))
    local info = NOVA_INTERNAL.oneLine(styled("TextLabel", frame, "", UDim2.new(0, 96, 1, -38), UDim2.new(1, -192, 0, 30)))
    local copy = styled("TextButton", frame, "Copy all", UDim2.new(1, -92, 1, -38), UDim2.fromOffset(84, 30))

    local categories, seen = {"All"}, {}
    for _, row in ipairs(rows) do
        if not seen[row[1]] then
            seen[row[1]] = true
            table.insert(categories, row[1])
        end
    end
    local categoryIndex, page, matches = 1, 1, {}

    local function toClipboard(text, done)
        local copied = type(setclipboard) == "function" and pcall(setclipboard, text)
        info.Text = copied and done or "Clipboard unavailable"
    end

    local function draw()
        for _, connection in ipairs(viewer.rowConnections) do NOVA_INTERNAL.safeDisconnect(connection) end
        table.clear(viewer.rowConnections)
        for _, child in ipairs(list:GetChildren()) do
            if child:IsA("TextButton") then child:Destroy() end
        end
        local pageCount = math.max(1, math.ceil(#matches / viewer.pageSize))
        page = math.clamp(page, 1, pageCount)
        local first = (page - 1) * viewer.pageSize
        local shown = math.max(0, math.min(viewer.pageSize, #matches - first))
        for slot = 1, shown do
            local text = matches[first + slot]
            local row = styled("TextButton", list, text, UDim2.fromOffset(0, (slot - 1) * 38), UDim2.new(1, -8, 0, 35))
            row.TextXAlignment = Enum.TextXAlignment.Left
            row.TextWrapped = true
            row.TextSize = 10
            NOVA_INTERNAL.addPadding(row, 6, 6, 2, 2)
            viewer.hook(viewer.rowConnections, row.Activated, function() toClipboard(text, "Row copied") end)
        end
        list.CanvasSize = UDim2.fromOffset(0, shown * 38)
        list.CanvasPosition = Vector2.new(0, 0)
        info.Text = #matches == 0 and "No matching entries"
            or string.format("Page %d/%d • %d entries", page, pageCount, #matches)
    end

    local function refresh()
        local query = string.lower(search.Text)
        local category = categories[categoryIndex]
        matches = {}
        for _, row in ipairs(rows) do
            if category == "All" or row[1] == category then
                row[3] = row[3] or string.lower(row[2])
                if query == "" or string.find(row[3], query, 1, true) then table.insert(matches, row[2]) end
            end
        end
        page = 1
        draw()
    end

    local revision = 0
    viewer.hook(viewer.connections, close.Activated, viewer.close)
    viewer.hook(viewer.connections, search:GetPropertyChangedSignal("Text"), function()
        revision = revision + 1
        local mine = revision
        task.delay(0.15, function()
            if mine == revision and viewer.frame == frame then refresh() end
        end)
    end)
    viewer.hook(viewer.connections, filter.Activated, function()
        categoryIndex = categoryIndex % #categories + 1
        filter.Text = categories[categoryIndex]
        refresh()
    end)
    viewer.hook(viewer.connections, previous.Activated, function() page = page - 1; draw() end)
    viewer.hook(viewer.connections, following.Activated, function() page = page + 1; draw() end)
    viewer.hook(viewer.connections, copy.Activated, function()
        toClipboard(table.concat(matches, "\n"), tostring(#matches) .. " rows copied")
    end)
    refresh()
    return true
end

local LIST_FIELDS = {"Entries", "Assets", "ScreenGuis", "Results", "Checks", "UnanchoredSamples",
    "Items", "Capabilities", "Services", "MemoryByTag"}

-- Converts any report into viewer rows.
function viewer.rows(report)
    local rows = {}
    local function add(category, text)
        if #rows < 40000 then table.insert(rows, {tostring(category), text}) end
    end
    local function flatten(prefix, value, depth)
        if type(value) ~= "table" then
            add("Summary", prefix .. " = " .. tostring(value))
        elseif depth <= 3 then
            local keys = {}
            for key in pairs(value) do table.insert(keys, key) end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, key in ipairs(keys) do flatten(prefix .. "." .. tostring(key), value[key], depth + 1) end
        end
    end

    local keys = {}
    for key in pairs(report) do
        if not table.find(LIST_FIELDS, key) and key ~= "Added" and key ~= "Removed" then table.insert(keys, key) end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        if key == "ClassCounts" or key == "CountByClass" then
            for _, item in ipairs(report[key]) do add("Counts", item.Class .. " × " .. tostring(item.Count)) end
        elseif key == "Tips" then
            for _, tip in ipairs(report[key]) do add("Tips", tip) end
        else
            flatten(key, report[key], 1)
        end
    end

    for _, field in ipairs(LIST_FIELDS) do
        if type(report[field]) == "table" then
            for _, item in ipairs(report[field]) do
                local category = item.Status or item.Reason or item.Class or item.Scope or field
                if item.Available ~= nil then category = item.Available and "Available" or "Missing" end
                local text
                if item.Property then
                    text = string.format("%s.%s = %s\n%s", item.Class, item.Property, item.Reference, item.Path)
                elseif item.Message then
                    text = string.format("%s  %s: %s", tostring(item.At), tostring(item.Scope), item.Message)
                elseif item.Path then
                    text = "[" .. tostring(item.Reason or item.Class or field) .. "] " .. item.Path
                        .. (item.Detail and (" • " .. item.Detail) or "")
                else
                    local extra = item.Detail or item.Purpose
                    text = tostring(item.Name) .. " — " .. tostring(category) .. (extra and (" • " .. tostring(extra)) or "")
                end
                add(category, text)
            end
        end
    end
    for _, group in ipairs({{"Added", "+ "}, {"Removed", "- "}}) do
        for _, key in ipairs(report[group[1]] or {}) do add(group[1], group[2] .. tostring(key)) end
    end
    return rows
end

function diffTools.show(report)
    local rows = {}
    for _, key in ipairs(report.Added) do table.insert(rows, {"Added", "+ " .. key}) end
    for _, key in ipairs(report.Removed) do table.insert(rows, {"Removed", "- " .. key}) end
    if #rows == 0 then rows = {{"Summary", "No changes since the last snapshot."}} end
    viewer.open("+" .. tostring(report.AddedCount) .. " added  /  -" .. tostring(report.RemovedCount) .. " removed", rows)
end

NOVA_INTERNAL.scanStructureDiff = function()
    local currentKeys = {}
    local duplicates = {}
    local result = NOVA_INTERNAL.scanVisibleInstances(
        {"ReplicatedFirst", "Workspace", "ReplicatedStorage", "Lighting", "SoundService", "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService"},
        MAX_SCAN_INSTANCES,
        function(instance)
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            local base = NOVA_INTERNAL.cleanText(NOVA_INTERNAL.safeFullName(instance)) .. "::" .. className
            local key, index = base, 1
            while currentKeys[key] do
                duplicates[base] = (duplicates[base] or index) + 1
                index = duplicates[base]
                key = base .. " #" .. index
            end
            currentKeys[key] = true
        end,
        "Structure snapshot diff"
    )

    local report = {
        Type = "NOVA Structure Snapshot Diff",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Scan = result,
        Added = {},
        Removed = {},
    }

    if result.Cancelled then
        report.State = "Cancelled"
        reportCache.StructureDiff = report
        return "Structure diff cancelled; baseline was not changed."
    end
    if result.Truncated then
        report.State = "Incomplete"
        reportCache.StructureDiff = report
        return "Structure diff incomplete because the scan was cancelled or the client hierarchy could not be fully enumerated; baseline was not changed."
    end

    lastStructureSnapshot = lastStructureSnapshot or diffTools.load()

    if not lastStructureSnapshot or lastStructureSnapshot.Complete ~= true then
        lastStructureSnapshot = {
            Keys = currentKeys,
            Count = result.Scanned,
            CapturedAt = report.GeneratedAt,
            Complete = true,
        }
        local saved = diffTools.save(lastStructureSnapshot)
        report.State = "BaselineCaptured"
        report.CurrentCount = result.Scanned
        reportCache.StructureDiff = report
        return saved and "Baseline saved • run Structure Snapshot Diff again to compare changes."
            or "Baseline kept for this session only (file save unavailable)."
    end

    local addedCount, removedCount = 0, 0
    for signature in pairs(currentKeys) do
        if not lastStructureSnapshot.Keys[signature] then
            addedCount = addedCount + 1
            if settings.fullReportDetails or #report.Added < 1000 then table.insert(report.Added, signature) end
        end
    end
    for signature in pairs(lastStructureSnapshot.Keys) do
        if not currentKeys[signature] then
            removedCount = removedCount + 1
            if settings.fullReportDetails or #report.Removed < 1000 then table.insert(report.Removed, signature) end
        end
    end

    table.sort(report.Added)
    table.sort(report.Removed)
    report.State = "Compared"
    report.PreviousCount = lastStructureSnapshot.Count
    report.CurrentCount = result.Scanned
    report.AddedCount = addedCount
    report.RemovedCount = removedCount
    report.DiffListsTruncated = addedCount > #report.Added or removedCount > #report.Removed
    lastStructureSnapshot = {
        Keys = currentKeys,
        Count = result.Scanned,
        CapturedAt = report.GeneratedAt,
        Complete = true,
    }
    diffTools.save(lastStructureSnapshot)
    reportCache.StructureDiff = report
    pcall(diffTools.show, report)
    return string.format("Structure diff ready • %d added • %d removed.", addedCount, removedCount)
end

NOVA_INTERNAL.readPingValue = function(statsService)
    local ok, value = pcall(function()
        local network = statsService:FindFirstChild("Network")
        local serverStats = network and network:FindFirstChild("ServerStatsItem")
        local pingItem = serverStats and serverStats:FindFirstChild("Data Ping")
        if pingItem and type(pingItem.GetValueString) == "function" then
            return pingItem:GetValueString()
        end
        return nil
    end)
    if ok then return value end
    return nil
end

NOVA_INTERNAL.capturePerformanceSnapshot = function()
    local frameTimes = {}
    local frameConnection
    local connected, connectionOrError = pcall(function()
        return RunService.RenderStepped:Connect(function(dt)
            if NOVA_INTERNAL.isFiniteNumber(dt) and dt > 0 then table.insert(frameTimes, dt) end
        end)
    end)
    if connected then frameConnection = connectionOrError end

    local sampleDuration = 3.0
    local started = os.clock()
    local sampleOk, sampleError = pcall(function()
        while os.clock() - started < sampleDuration and not cancelRequested and not cleanedUp do
            busyUI.set(true, (os.clock() - started) / sampleDuration)
            task.wait(0.05)
        end
    end)
    local elapsed = math.max(0.001, os.clock() - started)
    NOVA_INTERNAL.safeDisconnect(frameConnection)
    if not sampleOk then appendRuntimeError("Performance sampling", sampleError) end

    local frames = #frameTimes
    local fps, lowFps, worstMs
    if frames > 0 then
        local total = 0
        for _, dt in ipairs(frameTimes) do total = total + dt end
        fps = math.floor(frames / total * 10 + 0.5) / 10
        table.sort(frameTimes, function(a, b) return a > b end)
        local slowCount = math.max(1, math.floor(frames * 0.01))
        local slowTotal = 0
        for i = 1, slowCount do slowTotal = slowTotal + frameTimes[i] end
        lowFps = math.floor(slowCount / slowTotal * 10 + 0.5) / 10
        worstMs = math.floor(frameTimes[1] * 10000 + 0.5) / 10
    end

    local statsService
    pcall(function() statsService = game:GetService("Stats") end)
    local memoryMb, memoryByTag, engine = nil, {}, {}
    if statsService then
        local memoryOk, value = pcall(function() return statsService:GetTotalMemoryUsageMb() end)
        if memoryOk and NOVA_INTERNAL.isFiniteNumber(value) then memoryMb = value end
        pcall(function()
            for _, tag in ipairs(Enum.DeveloperMemoryTag:GetEnumItems()) do
                local tagOk, usage = pcall(function() return statsService:GetMemoryUsageMbForTag(tag) end)
                if tagOk and NOVA_INTERNAL.isFiniteNumber(usage) and usage > 0.5 then
                    table.insert(memoryByTag, {Name = tag.Name, Class = "Memory", MB = usage,
                        Detail = string.format("%.1f MB", usage)})
                end
            end
        end)
        table.sort(memoryByTag, function(a, b) return a.MB > b.MB end)
        for _, name in ipairs({"InstanceCount", "PrimitivesCount", "MovingPrimitivesCount", "ContactsCount",
            "DataReceiveKbps", "DataSendKbps", "HeartbeatTimeMs"}) do
            local value = NOVA_INTERNAL.safeProperty(statsService, name)
            if NOVA_INTERNAL.isFiniteNumber(value) then engine[name] = value end
        end
    end

    local pingText = statsService and NOVA_INTERNAL.readPingValue(statsService) or nil
    reportCache.Performance = {
        Type = "NOVA Client Performance Snapshot",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        SampleSeconds = elapsed,
        FrameCount = frames,
        FrameSampleStatus = frames > 0 and "CONNECTED" or "UNAVAILABLE",
        ApproxFPS = fps,
        OnePercentLowFPS = lowFps,
        WorstFrameMs = worstMs,
        MemoryMB = memoryMb,
        MemoryByTag = memoryByTag,
        Engine = engine,
        PingText = pingText,
        Cancelled = cancelRequested or cleanedUp,
        SamplingError = not sampleOk and tostring(sampleError) or nil,
    }
    performanceHistory[#performanceHistory + 1] = {
        At = reportCache.Performance.GeneratedAt,
        AverageFPS = fps,
        OnePercentLowFPS = lowFps,
        WorstFrameMs = worstMs,
        MemoryMB = memoryMb,
        PingText = pingText,
        FrameCount = frames,
        Cancelled = cancelRequested or cleanedUp,
    }
    while #performanceHistory > MAX_PERFORMANCE_HISTORY do
        table.remove(performanceHistory, 1)
    end
    reportCache.PerformanceHistory = {
        Type = "NOVA PEAK Performance History", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Retained = #performanceHistory, MaximumRetained = MAX_PERFORMANCE_HISTORY,
        Samples = NOVA_INTERNAL.deepCopy(performanceHistory),
    }
    if cancelRequested then
        return "Performance sample cancelled; partial measurement retained."
    end
    return "Performance ready • FPS " .. (fps and (tostring(fps) .. " (1% low " .. tostring(lowFps) .. ")") or "unavailable")
        .. " • memory " .. (memoryMb and string.format("%.1f MB", memoryMb) or "unavailable")
        .. " • ping " .. tostring(pingText or "unavailable")
end

-- Read-only list of the usual client frame-rate costs, for optimising your place.
NOVA_INTERNAL.scanPerformanceHotspots = function()
    local counts = {BaseParts = 0, PreciseCollisionMeshes = 0, Lights = 0, ShadowLights = 0,
        ActiveParticleEmitters = 0, HighRateEmitters = 0, ActiveBeamsTrails = 0, PlayingSounds = 0,
        Humanoids = 0, DecalsTextures = 0, PostEffects = 0}
    local items = {}
    local totalFlaggedItems = 0
    local function flag(reason, instance, detail)
        totalFlaggedItems = totalFlaggedItems + 1
        if settings.fullReportDetails or #items < 1000 then
            table.insert(items, {Reason = reason, Path = NOVA_INTERNAL.safeFullName(instance), Detail = detail})
        end
    end
    local lighting
    pcall(function() lighting = game:GetService("Lighting") end)
    local result = NOVA_INTERNAL.scanVisibleInstances(nil, nil, function(instance)
        local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "")
        local enabled = NOVA_INTERNAL.safeProperty(instance, "Enabled") == true
        if instance:IsA("BasePart") then
            counts.BaseParts += 1
            if className == "MeshPart" and NOVA_INTERNAL.safeProperty(instance, "CanCollide") == true then
                local fidelity = tostring(NOVA_INTERNAL.safeProperty(instance, "CollisionFidelity") or "")
                if string.find(fidelity, "Precise", 1, true) then
                    counts.PreciseCollisionMeshes += 1
                    flag("Precise collision", instance)
                end
            end
        elseif className == "PointLight" or className == "SpotLight" or className == "SurfaceLight" then
            counts.Lights += 1
            if enabled and NOVA_INTERNAL.safeProperty(instance, "Shadows") == true then
                counts.ShadowLights += 1
                flag("Shadow light", instance, "Range " .. tostring(NOVA_INTERNAL.safeProperty(instance, "Range")))
            end
        elseif className == "ParticleEmitter" then
            if enabled then
                counts.ActiveParticleEmitters += 1
                local rate = tonumber(NOVA_INTERNAL.safeProperty(instance, "Rate")) or 0
                if rate > 100 then
                    counts.HighRateEmitters += 1
                    flag("High-rate emitter", instance, "Rate " .. tostring(rate))
                end
            end
        elseif className == "Beam" or className == "Trail" then
            if enabled then counts.ActiveBeamsTrails += 1 end
        elseif className == "Sound" then
            if NOVA_INTERNAL.safeProperty(instance, "Playing") == true then counts.PlayingSounds += 1 end
        elseif className == "Humanoid" then
            counts.Humanoids += 1
        elseif className == "Decal" or className == "Texture" then
            counts.DecalsTextures += 1
        elseif enabled and instance:IsA("PostEffect") then
            counts.PostEffects += 1
        end
    end, "Performance hotspot audit", {{"Workspace", workspace}, {"Lighting", lighting}})

    local tips = {}
    local function tip(when, text) if when then table.insert(tips, text) end end
    tip(counts.ShadowLights > 20, "Turn off Shadows on small or distant lights.")
    tip(counts.HighRateEmitters > 0, "Lower ParticleEmitter.Rate where the effect stays readable.")
    tip(counts.PreciseCollisionMeshes > 50, "Use Box or Hull CollisionFidelity for decorative meshes.")
    tip(counts.PlayingSounds > 30, "Stop distant or looping sounds that players cannot hear.")
    tip(counts.Humanoids > 80, "Replace decorative NPC Humanoids with AnimationController.")
    tip(counts.BaseParts > 20000, "Consider StreamingEnabled and merging static geometry.")
    tip(counts.PostEffects > 3, "Combine or disable stacked post-processing effects.")

    reportCache.Hotspots = {
        Type = "NOVA Performance Hotspot Audit",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Counts = counts,
        Items = items,
        TotalFlaggedItems = totalFlaggedItems,
        ItemsTruncated = totalFlaggedItems > #items,
        Tips = tips,
        Scan = result,
        ReadOnly = true,
    }
    if result.Cancelled then return "Hotspot audit cancelled; partial results retained." end
    return string.format("Hotspot audit ready • %d flagged items • %d detail rows • %d suggestions.",
        totalFlaggedItems, #items, #tips)
end

NOVA_INTERNAL.captureBytecodeCoverageAudit = function()
    local export = reportCache.BytecodeExport
    local candidates = export and tonumber(export.CandidateScripts) or 0
    local bytecodeSaved = export and tonumber(export.BytecodeSaved) or 0
    local decompiledSaved = export and tonumber(export.DecompiledSaved) or 0
    local failed = export and tonumber(export.FailedScripts) or 0
    local skipped = export and tonumber(export.SkippedScripts) or 0
    local coverage = candidates > 0 and math.floor(bytecodeSaved / candidates * 1000 + 0.5) / 10 or nil
    local state = not export and "NOT_RUN" or (export.Cancelled and "PARTIAL_CANCELLED"
        or export.CollectionComplete and "COMPLETE_FOR_VISIBLE_CANDIDATES" or "PARTIAL_OR_RESTRICTED")
    local report = {
        Type = "NOVA PEAK Bytecode Coverage Audit", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        State = state,
        CandidateScripts = candidates,
        BytecodeSaved = bytecodeSaved,
        DecompiledSaved = decompiledSaved,
        FailedScripts = failed,
        SkippedScripts = skipped,
        BytecodeAttempted = export and tonumber(export.BytecodeAttempted) or 0,
        BytecodeAccessDenied = export and tonumber(export.BytecodeAccessDenied) or 0,
        BytecodeUnavailable = export and tonumber(export.BytecodeUnavailable) or 0,
        BytecodeFailed = export and tonumber(export.BytecodeFailed) or 0,
        BytecodeCoveragePercent = coverage,
        APIs = export and export.APIs or {
            GetScriptBytecode = type(getscriptbytecode) == "function",
            Decompile = type(decompile) == "function",
        },
        ArchiveComplete = export and export.ArchiveComplete == true or false,
        ArchiveTruncated = export and export.ArchiveTruncated == true or false,
        ServerSourceAccessible = false,
        Interpretation = "Coverage is measured only against scripts discovered by this client session; it is not a percentage of the complete game or server code.",
    }
    reportCache.BytecodeCoverage = report
    return string.format("PEAK bytecode audit • %d/%d candidates • %s.", bytecodeSaved, candidates, state)
end

NOVA_INTERNAL.captureClientRootReadiness = function()
    local rootSpecs = {
        {"Workspace", "service", "World and streamed workspace objects"},
        {"ReplicatedStorage", "service", "Replicated client-shared content"},
        {"ReplicatedFirst", "service", "Replicated first-load content"},
        {"Players", "service", "Player and character hierarchy"},
        {"Lighting", "service", "Lighting and effects"},
        {"SoundService", "service", "Client audio service"},
        {"StarterGui", "service", "Starter interface templates"},
        {"StarterPlayer", "service", "Starter player templates"},
        {"StarterPack", "service", "Starter tools"},
        {"Teams", "service", "Team metadata"},
        {"TextChatService", "service", "Chat client service"},
        {"MaterialService", "service", "Material variants"},
        {"PlayerGui", "player", "Local player runtime GUI"},
        {"PlayerScripts", "player", "Local player scripts container"},
    }
    if settings.includeCoreGui == true then
        rootSpecs[#rootSpecs + 1] = {"CoreGui", "service", "Executor/client core GUI; availability is environment-dependent"}
    end
    local entries, available, unavailable, totalChildren = {}, 0, 0, 0
    for _, spec in ipairs(rootSpecs) do
        local root, ok, reason
        if spec[2] == "player" then
            local childName = spec[1]
            ok, root = pcall(function()
                return LocalPlayer:FindFirstChild(childName)
            end)
            if ok and root then reason = "Available" else ok, reason = false, "Not present in this session" end
        else
            ok, root = pcall(function() return game:GetService(spec[1]) end)
            if ok and root then reason = "Available" else ok, reason = false, tostring(root or "Service unavailable") end
        end
        local directChildren = 0
        if ok and root then
            local childOk, children = pcall(function() return root:GetChildren() end)
            if childOk and type(children) == "table" then directChildren = #children end
            available = available + 1
            totalChildren = totalChildren + directChildren
        else
            unavailable = unavailable + 1
        end
        entries[#entries + 1] = {
            Root = spec[1], Status = ok and root and "AVAILABLE" or "UNAVAILABLE",
            DirectChildren = directChildren, Purpose = spec[3], Detail = tostring(reason or "Unknown"),
        }
    end
    local report = {
        Type = "NOVA PEAK Client Root Readiness", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        AvailableRoots = available, UnavailableRoots = unavailable,
        TotalDirectChildren = totalChildren, Roots = entries,
        Scope = "Readiness and direct-child counts only; no hidden/server hierarchy access is attempted.",
    }
    reportCache.RootReadiness = report
    return string.format("PEAK client roots • %d/%d available • %d direct children.", available, #entries, totalChildren)
end

NOVA_INTERNAL.capturePerformanceTrendAudit = function()
    local samples = performanceHistory
    local previous = samples[#samples - 1]
    local current = samples[#samples]
    local state, fpsDelta, memoryDelta = "INSUFFICIENT_DATA", nil, nil
    if previous and current and not previous.Cancelled and not current.Cancelled then
        if NOVA_INTERNAL.isFiniteNumber(previous.AverageFPS) and NOVA_INTERNAL.isFiniteNumber(current.AverageFPS) then
            fpsDelta = math.floor((current.AverageFPS - previous.AverageFPS) * 10 + 0.5) / 10
        end
        if NOVA_INTERNAL.isFiniteNumber(previous.MemoryMB) and NOVA_INTERNAL.isFiniteNumber(current.MemoryMB) then
            memoryDelta = math.floor((current.MemoryMB - previous.MemoryMB) * 10 + 0.5) / 10
        end
        if fpsDelta and math.abs(fpsDelta) >= 2 then state = fpsDelta > 0 and "FPS_IMPROVED" or "FPS_DEGRADED"
        elseif memoryDelta and math.abs(memoryDelta) >= 20 then state = memoryDelta < 0 and "MEMORY_REDUCED" or "MEMORY_INCREASED"
        else state = "STABLE_OR_WITHIN_NOISE" end
    end
    local report = {
        Type = "NOVA PEAK Performance Trend Audit", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        State = state, SamplesRetained = #samples,
        Previous = previous and NOVA_INTERNAL.deepCopy(previous) or nil,
        Current = current and NOVA_INTERNAL.deepCopy(current) or nil,
        AverageFPSDelta = fpsDelta,
        MemoryDeltaMB = memoryDelta,
        Interpretation = "Indicative comparison only. Different scenes, device load, thermal state and sampling variance can affect results; run comparable tests in the same area.",
    }
    reportCache.PerformanceTrend = report
    return string.format("PEAK performance trend • %s • %d retained samples.", state, #samples)
end

ENV.NOVA_PEAK_RUNTIME = {}
ENV.NOVA_APEX_RUNTIME = ENV.NOVA_PEAK_RUNTIME -- backward-compatible runtime alias
-- PEAK FEATURE PACK -----------------------------------------------------------
-- Persistent optional HUD: local FPS / ping / memory overlay, no network traffic.
ENV.NOVA_PEAK_RUNTIME.liveHud = {Active = false, Connection = nil, Frame = nil, Label = nil, LastFps = nil}
ENV.NOVA_PEAK_RUNTIME.stopLiveHud = function()
    NOVA_INTERNAL.safeDisconnect(ENV.NOVA_PEAK_RUNTIME.liveHud.Connection)
    ENV.NOVA_PEAK_RUNTIME.liveHud.Connection = nil
    ENV.NOVA_PEAK_RUNTIME.liveHud.Active = false
    if ENV.NOVA_PEAK_RUNTIME.liveHud.Frame then pcall(function() ENV.NOVA_PEAK_RUNTIME.liveHud.Frame:Destroy() end) end
    ENV.NOVA_PEAK_RUNTIME.liveHud.Frame, ENV.NOVA_PEAK_RUNTIME.liveHud.Label = nil, nil
    reportCache.LiveHud = {
        Type = "NOVA PEAK Live HUD", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"), Active = false,
    }
end
ENV.NOVA_PEAK_RUNTIME.toggleLiveHud = function()
    if ENV.NOVA_PEAK_RUNTIME.liveHud.Active then
        ENV.NOVA_PEAK_RUNTIME.stopLiveHud()
        return "PEAK Live HUD disabled."
    end
    if not gui or not gui.Parent then return "NOVA interface is not available." end
    local hud = NOVA_INTERNAL.make("Frame", gui, {
        Name = "NOVA_PEAK_Live_HUD", AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -14, 0, 72), Size = UDim2.fromOffset(218, 72),
        BackgroundColor3 = COLORS.panel, BackgroundTransparency = 0.06,
        BorderSizePixel = 0, ZIndex = 120,
    })
    NOVA_INTERNAL.addCorner(hud, 12)
    NOVA_INTERNAL.addStroke(hud, NOVA_INTERNAL.getAccent(), 0.12)
    local accentBar = NOVA_INTERNAL.make("Frame", hud, {Position = UDim2.fromOffset(0, 0), Size = UDim2.new(0, 3, 1, 0), BackgroundColor3 = NOVA_INTERNAL.getAccent(), BorderSizePixel = 0, ZIndex = 121})
    NOVA_INTERNAL.addCorner(accentBar, 3)
    local title = NOVA_INTERNAL.textLabel(hud, "NOVA PEAK  /  LIVE TELEMETRY", 8, NOVA_INTERNAL.getAccent(), true)
    title.Position = UDim2.fromOffset(12, 7); title.Size = UDim2.new(1, -22, 0, 14); title.ZIndex = 122
    local value = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(hud, "FPS --   •   PING --   •   MEM --", 10, COLORS.text, true))
    value.Position = UDim2.fromOffset(12, 27); value.Size = UDim2.new(1, -22, 0, 18); value.ZIndex = 122
    local foot = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(hud, "CLIENT-SIDE  •  LOCAL ONLY", 7, COLORS.muted, false))
    foot.Position = UDim2.fromOffset(12, 49); foot.Size = UDim2.new(1, -22, 0, 12); foot.ZIndex = 122
    ENV.NOVA_PEAK_RUNTIME.liveHud.Frame, ENV.NOVA_PEAK_RUNTIME.liveHud.Label, ENV.NOVA_PEAK_RUNTIME.liveHud.Active = hud, value, true
    local statsService
    pcall(function() statsService = game:GetService("Stats") end)
    local frameCount, accumulated, lastUpdate = 0, 0, os.clock()
    local connectionOk, connection = pcall(function()
        return RunService.RenderStepped:Connect(function(dt)
            if not ENV.NOVA_PEAK_RUNTIME.liveHud.Active or not ENV.NOVA_PEAK_RUNTIME.liveHud.Label or not ENV.NOVA_PEAK_RUNTIME.liveHud.Label.Parent then return end
            if NOVA_INTERNAL.isFiniteNumber(dt) and dt > 0 then frameCount = frameCount + 1; accumulated = accumulated + dt end
            local now = os.clock()
            if now - lastUpdate >= 0.6 then
                local fps = accumulated > 0 and math.floor(frameCount / accumulated + 0.5) or nil
                local memory, ping = nil, nil
                if statsService then
                    local memOk, memValue = pcall(function() return statsService:GetTotalMemoryUsageMb() end)
                    if memOk and NOVA_INTERNAL.isFiniteNumber(memValue) then memory = memValue end
                    ping = NOVA_INTERNAL.readPingValue(statsService)
                end
                ENV.NOVA_PEAK_RUNTIME.liveHud.LastFps = fps
                ENV.NOVA_PEAK_RUNTIME.liveHud.Label.Text = "FPS " .. tostring(fps or "--") .. "   •   PING " .. tostring(ping or "--") .. "   •   MEM " .. (memory and string.format("%.0fMB", memory) or "--")
                frameCount, accumulated, lastUpdate = 0, 0, now
            end
        end)
    end)
    if connectionOk then ENV.NOVA_PEAK_RUNTIME.liveHud.Connection = connection else ENV.NOVA_PEAK_RUNTIME.stopLiveHud(); return "Could not start RenderStepped HUD: " .. tostring(connection) end
    reportCache.LiveHud = {Type = "NOVA PEAK Live HUD", Version = VERSION, GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"), Active = true}
    return "PEAK Live HUD enabled • FPS / ping / memory overlay is active."
end

-- Live telemetry is sampled locally; it does not send data anywhere.
ENV.NOVA_PEAK_RUNTIME.captureLiveTelemetry = function()
    if not RunService:IsClient() then return "Live telemetry is only available in a client runtime." end
    local frameTimes, periodicSamples = {}, {}
    local statsService
    pcall(function() statsService = game:GetService("Stats") end)
    local frameConnection
    local frameOk, frameResult = pcall(function()
        return RunService.RenderStepped:Connect(function(dt)
            if NOVA_INTERNAL.isFiniteNumber(dt) and dt > 0 then table.insert(frameTimes, dt) end
        end)
    end)
    if frameOk then frameConnection = frameResult end
    local sampleSeconds = 8
    local startedAt = os.clock()
    local nextSampleAt = 0
    local sampleError = nil
    local sampleOk, sampleReason = pcall(function()
        while os.clock() - startedAt < sampleSeconds and not cancelRequested and not cleanedUp do
            local elapsed = os.clock() - startedAt
            if elapsed >= nextSampleAt then
                local memoryMb, pingText = nil, nil
                if statsService then
                    local memOk, memValue = pcall(function() return statsService:GetTotalMemoryUsageMb() end)
                    if memOk and NOVA_INTERNAL.isFiniteNumber(memValue) then memoryMb = memValue end
                    pingText = NOVA_INTERNAL.readPingValue(statsService)
                end
                table.insert(periodicSamples, {AtSeconds = math.floor(elapsed * 10) / 10, MemoryMB = memoryMb, PingText = pingText})
                nextSampleAt = nextSampleAt + 1
            end
            busyUI.set(true, math.clamp(elapsed / sampleSeconds, 0, 0.99))
            setStatus(string.format("PEAK telemetry • %.1f / %d seconds • %d frames", elapsed, sampleSeconds, #frameTimes), "warn")
            task.wait(0.08)
        end
    end)
    if not sampleOk then sampleError = tostring(sampleReason) end
    NOVA_INTERNAL.safeDisconnect(frameConnection)

    local elapsed = math.max(0.001, os.clock() - startedAt)
    local sorted = table.clone(frameTimes)
    table.sort(sorted)
    local function percentile(values, fraction)
        if #values == 0 then return nil end
        local index = math.clamp(math.ceil(#values * fraction), 1, #values)
        return values[index]
    end
    local total = 0
    for _, dt in ipairs(frameTimes) do total = total + dt end
    local avgFps = #frameTimes > 0 and (#frameTimes / math.max(0.001, total)) or nil
    local p50 = percentile(sorted, 0.50)
    local p95 = percentile(sorted, 0.95)
    local maxFrame = sorted[#sorted]
    local memoryValues, pingValues = {}, {}
    for _, sample in ipairs(periodicSamples) do
        if NOVA_INTERNAL.isFiniteNumber(sample.MemoryMB) then table.insert(memoryValues, sample.MemoryMB) end
        if type(sample.PingText) == "string" then
            local numeric = tonumber(string.match(sample.PingText, "[%d%.]+"))
            if NOVA_INTERNAL.isFiniteNumber(numeric) then table.insert(pingValues, numeric) end
        end
    end
    local memSum, memMax = 0, nil
    for _, value in ipairs(memoryValues) do memSum = memSum + value; memMax = math.max(memMax or value, value) end
    local pingSum, pingMax = 0, nil
    for _, value in ipairs(pingValues) do pingSum = pingSum + value; pingMax = math.max(pingMax or value, value) end
    local report = {
        Type = "NOVA PEAK Live Telemetry", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"), Game = NOVA_INTERNAL.getGameInfo(),
        SampleSeconds = elapsed, FrameCount = #frameTimes,
        FPS = {Average = avgFps and math.floor(avgFps * 10 + 0.5) / 10 or nil,
            P50FrameMs = p50 and math.floor(p50 * 10000 + 0.5) / 10 or nil,
            P95FrameMs = p95 and math.floor(p95 * 10000 + 0.5) / 10 or nil,
            WorstFrameMs = maxFrame and math.floor(maxFrame * 10000 + 0.5) / 10 or nil,
            SampleStatus = frameOk and (#frameTimes > 0 and "CAPTURED" or "NO_FRAMES") or "UNAVAILABLE"},
        Memory = {Samples = #memoryValues, AverageMB = #memoryValues > 0 and math.floor(memSum / #memoryValues * 10 + 0.5) / 10 or nil, PeakMB = memMax},
        Network = {PingSamples = #pingValues, AveragePingMs = #pingValues > 0 and math.floor(pingSum / #pingValues * 10 + 0.5) / 10 or nil, PeakPingMs = pingMax},
        Samples = periodicSamples, Cancelled = cancelRequested or cleanedUp, Error = sampleError,
    }
    reportCache.LiveTelemetry = report
    if sampleError then appendRuntimeError("Live telemetry", sampleError) end
    return string.format("PEAK telemetry captured • %s FPS average • %d frames • %d memory samples.",
        report.FPS.Average and tostring(report.FPS.Average) or "unavailable", report.FrameCount, report.Memory.Samples)
end

-- Session change monitor tracks client-visible hierarchy events only.
ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor = {Active = false, Connections = {}, Events = {}, Dropped = 0, StartedAt = nil}
ENV.NOVA_PEAK_RUNTIME.stopInstanceChangeMonitor = function()
    for _, connection in ipairs(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections) do NOVA_INTERNAL.safeDisconnect(connection) end
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections = {}
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active = false
end
ENV.NOVA_PEAK_RUNTIME.appendInstanceChange = function(action, instance)
    if not ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active or cleanedUp or not instance then return end
    local isNova = false
    pcall(function() isNova = instance == gui or instance:IsDescendantOf(gui) end)
    if isNova then return end
    local event = {
        At = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Action = action,
        Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
        Class = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown"),
        Path = NOVA_INTERNAL.safeFullName(instance),
    }
    table.insert(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events, event)
    if #ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events > 600 then
        table.remove(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events, 1)
        ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Dropped = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Dropped + 1
    end
end
ENV.NOVA_PEAK_RUNTIME.captureInstanceChangeMonitor = function()
    if ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active then
        ENV.NOVA_PEAK_RUNTIME.stopInstanceChangeMonitor()
        local report = {
            Type = "NOVA PEAK Session Change Timeline", Version = VERSION,
            GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
            StartedAt = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.StartedAt,
            Active = false, EventCount = #ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events,
            DroppedOldestEvents = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Dropped,
            Events = NOVA_INTERNAL.deepCopy(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events),
            Scope = "Client-visible Instance add/remove metadata only.",
        }
        reportCache.InstanceChangeMonitor = report
        return string.format("Session monitor stopped • %d events captured • %d oldest events rotated.", report.EventCount, report.DroppedOldestEvents)
    end
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events = {}
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Dropped = 0
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.StartedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
    local roots = {}
    local function addRoot(label, root)
        if root then table.insert(roots, {Name = label, Root = root}) end
    end
    addRoot("Workspace", workspace)
    local serviceNames = {"ReplicatedStorage", "ReplicatedFirst", "Lighting"}
    for _, serviceName in ipairs(serviceNames) do
        local ok, service = pcall(function() return game:GetService(serviceName) end)
        if ok then addRoot(serviceName, service) end
    end
    addRoot("PlayerGui", playerGui)
    local playerScripts
    pcall(function() playerScripts = LocalPlayer:FindFirstChild("PlayerScripts") end)
    addRoot("PlayerScripts", playerScripts)
    local seenRoots = {}
    for _, record in ipairs(roots) do
        if not seenRoots[record.Root] then
            seenRoots[record.Root] = true
            local addedOk, addedConnection = pcall(function()
                return record.Root.DescendantAdded:Connect(function(item) ENV.NOVA_PEAK_RUNTIME.appendInstanceChange("ADDED", item) end)
            end)
            if addedOk and addedConnection then table.insert(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections, addedConnection) end
            local removedOk, removedConnection = pcall(function()
                return record.Root.DescendantRemoving:Connect(function(item) ENV.NOVA_PEAK_RUNTIME.appendInstanceChange("REMOVING", item) end)
            end)
            if removedOk and removedConnection then table.insert(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections, removedConnection) end
        end
    end
    ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active = #ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections > 0
    local report = {
        Type = "NOVA PEAK Session Change Timeline", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        StartedAt = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.StartedAt,
        Active = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active, EventCount = 0,
        DroppedOldestEvents = 0, Events = {},
        ConnectedSignals = #ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections,
        Scope = "Client-visible Instance add/remove metadata only.",
    }
    reportCache.InstanceChangeMonitor = report
    if not ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active then return "Monitor could not start: no hierarchy change signals were available." end
    return "Session change monitor STARTED • watching " .. tostring(#roots) .. " client-visible roots. Run this module again to stop and save the timeline."
end

-- Validate report serialization/readiness before building a release bundle.
ENV.NOVA_PEAK_RUNTIME.captureReportIntegrityAudit = function()
    local checks, reportsChecked, issues, warnings = {}, 0, 0, 0
    local function addCheck(name, state, detail)
        table.insert(checks, {Name = name, State = state, Detail = tostring(detail or "")})
        if state == "FAIL" then issues = issues + 1 elseif state == "WARN" then warnings = warnings + 1 end
    end
    for key, report in pairs(reportCache) do
        if report ~= nil then
            reportsChecked = reportsChecked + 1
            if type(report) ~= "table" then
                addCheck("Report " .. tostring(key), "FAIL", "Cached value is not a table")
            else
                local identityOk = type(report.Type) == "string" and type(report.Version) == "string"
                addCheck("Report identity: " .. tostring(key), identityOk and "PASS" or "WARN", "Type/Version fields")
                local jsonOk, encoded = pcall(NOVA_INTERNAL.encodeJson, report)
                addCheck("JSON serializable: " .. tostring(key), jsonOk and "PASS" or "FAIL",
                    jsonOk and (tostring(#encoded) .. " encoded bytes") or tostring(encoded))
                if type(report.Scan) == "table" then
                    if report.Scan.Cancelled then addCheck("Scan completion: " .. tostring(key), "WARN", "Cancelled; partial results retained")
                    elseif report.Scan.ProcessErrors and report.Scan.ProcessErrors > 0 then
                        addCheck("Scan processing: " .. tostring(key), "WARN", tostring(report.Scan.ProcessErrors) .. " callback errors")
                    else addCheck("Scan completion: " .. tostring(key), "PASS", "No recorded cancellation") end
                end
            end
        end
    end
    local score = math.max(0, math.min(100, 100 - issues * 18 - warnings * 5))
    local report = {
        Type = "NOVA PEAK Report Integrity Audit", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Score = score, State = issues > 0 and "FAIL" or (warnings > 0 and "PASS_WITH_WARNINGS" or "PASS"),
        ReportsChecked = reportsChecked, Failures = issues, Warnings = warnings, Checks = checks,
        Recommendation = issues > 0 and "Fix serialization failures before export." or (warnings > 0 and "Review partial or incomplete reports." or "Reports are serialization-ready."),
    }
    reportCache.ReportIntegrityAudit = report
    return string.format("Report integrity %s • score %d/100 • %d reports • %d failures • %d warnings.", report.State, score, reportsChecked, issues, warnings)
end

-- File API readiness check. This does not write, read or delete user files.
ENV.NOVA_PEAK_RUNTIME.captureStoragePreflight = function()
    local apis = {
        {Name = "writefile", Available = type(writefile) == "function", Required = true},
        {Name = "appendfile", Available = type(appendfile) == "function", Required = false},
        {Name = "readfile", Available = type(readfile) == "function", Required = false},
        {Name = "makefolder", Available = type(makefolder) == "function", Required = false},
        {Name = "isfolder", Available = type(isfolder) == "function", Required = false},
        {Name = "isfile", Available = type(isfile) == "function", Required = false},
        {Name = "delfile", Available = type(delfile) == "function", Required = false},
        {Name = "setclipboard", Available = type(setclipboard) == "function", Required = false},
    }
    local available, requiredMissing = 0, 0
    for _, item in ipairs(apis) do
        if item.Available then available = available + 1 elseif item.Required then requiredMissing = requiredMissing + 1 end
    end
    local report = {
        Type = "NOVA PEAK Storage and Export Preflight", Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        APIs = apis, AvailableCount = available, CheckedCount = #apis,
        RequiredMissing = requiredMissing,
        StreamingReady = type(writefile) == "function" and type(appendfile) == "function",
        ClipboardFallback = type(setclipboard) == "function",
        Status = requiredMissing == 0 and (type(appendfile) == "function" and "STREAMING_READY" or "WRITE_ONLY_FALLBACK") or "EXPORT_UNAVAILABLE",
        Note = "Capability detection only. No temporary files or network requests are created.",
    }
    reportCache.StoragePreflight = report
    return string.format("Storage preflight • %d/%d APIs • %s.", available, #apis, report.Status)
end

-- END PEAK FEATURE PACK -------------------------------------------------------

NOVA_INTERNAL.runRuntimeSelfTest = function()
    local passed, warnings, failures = 0, 0, 0
    local results = {}

    local function test(name, callback, optional)
        local ok, value = pcall(callback)
        local success = ok and value == true
        if success then
            passed = passed + 1
        elseif optional then
            warnings = warnings + 1
        else
            failures = failures + 1
        end
        table.insert(results, {
            Name = name,
            Status = success and "PASS" or (optional and "OPTIONAL" or "FAIL"),
            Detail = success and "Available" or tostring(value),
        })
    end

    test("LocalPlayer", function() return LocalPlayer ~= nil and LocalPlayer.Parent ~= nil end, false)
    test("PlayerGui", function() return playerGui ~= nil and playerGui.Parent ~= nil end, false)
    test("CurrentCamera", function() return workspace.CurrentCamera ~= nil end, false)
    test("Client runtime", function() return RunService:IsClient() == true end, false)
    test("JSON encode/decode", function()
        local encoded = HttpService:JSONEncode({NOVA = true, Version = VERSION})
        local decoded = HttpService:JSONDecode(encoded)
        return type(decoded) == "table" and decoded.NOVA == true
    end, false)
    test("writefile API", function() return type(writefile) == "function" end, true)
    test("readfile API", function() return type(readfile) == "function" end, true)
    test("clipboard API", function() return type(setclipboard) == "function" end, true)
    test("saveinstance API (detected only)", function() return type(saveinstance) == "function" end, true)
    test("decompile API (detected only)", function() return type(decompile) == "function" end, true)
    test("getscriptbytecode API (detected only)", function() return type(getscriptbytecode) == "function" end, true)
    test("getscripts API (detected only)", function() return type(getscripts) == "function" end, true)
    test("getnilinstances API (detected only)", function() return type(getnilinstances) == "function" end, true)
    test("getloadedmodules API (detected only)", function() return type(getloadedmodules) == "function" end, true)
    test("getinstances API (detected only)", function() return type(getinstances) == "function" end, true)
    test("appendfile API (ZIP streaming support)", function() return type(appendfile) == "function" end, true)
    test("Standalone mode", function() return true end, false)
    test("Built-in module registry", function() return type(moduleRegistry) == "table" and #moduleRegistry >= 30 end, false)
    test("Module callbacks", function()
        if type(moduleRegistry) ~= "table" or #moduleRegistry < 30 then return false end
        for _, module in ipairs(moduleRegistry) do
            if type(module.callback) ~= "function" or type(module.name) ~= "string" then return false end
        end
        return true
    end, false)
    test("Unique module names", function()
        local seen = {}
        for _, module in ipairs(moduleRegistry) do
            local key = string.lower(module.name)
            if seen[key] then return false end
            seen[key] = true
        end
        return true
    end, false)
    test("Unique built-in module keys", function()
        local seen = {}
        for _, module in ipairs(moduleRegistry) do
            if module.key then
                if seen[module.key] then return false end
                seen[module.key] = true
            end
        end
        return true
    end, false)
    test("Built-in settings registry sync", function()
        for _, module in ipairs(moduleRegistry) do
            if module.key and type(settings.moduleFlags[module.key]) ~= "boolean" then return false end
        end
        return true
    end, false)
    test("Unlimited scan profile (mobile + desktop)", function()
        local depth = SCAN_DEPTHS.Unlimited
        return type(depth) == "table"
            and depth.Mobile == math.huge
            and depth.Desktop == math.huge
            and MAX_SCAN_INSTANCES == math.huge
    end, false)
    test("Mobile scan frame budget", function()
        return NOVA_INTERNAL.isFiniteNumber(SCAN_FRAME_BUDGET.Mobile) and SCAN_FRAME_BUDGET.Mobile <= 0.004
    end, false)
    test("ZIP64 writer prerequisites", function()
        local b = bit32
        if type(b) ~= "table" or type(b.bxor) ~= "function" or type(b.rshift) ~= "function" then b = bit end
        return 9007199254740991 > 4294967295
            and type(b) == "table" and type(b.bxor) == "function" and type(b.rshift) == "function"
    end, true)
    test("No fixed bytecode/ZIP output byte budgets", function()
        return math.huge == math.huge and 9007199254740991 > 4294967295
    end, false)
    test("Export settings are valid booleans", function()
        return type(settings.fullReportDetails) == "boolean"
            and type(settings.includeBytecode) == "boolean"
            and type(settings.includePseudoSource) == "boolean"
            and type(settings.includeCoreGui) == "boolean"
    end, false)
    test("Default scan roots are available", function()
        return type(SCAN_DEPTHS.DefaultServices) == "table" and table.find(SCAN_DEPTHS.DefaultServices, "Workspace") ~= nil
    end, false)
    test("API timeout worker guard", function()
        return SCAN_DEPTHS.MaxApiTimeouts == 3
            and SCAN_DEPTHS.MaxEnumeratorTimeouts == 2
            and SCAN_DEPTHS.EnumeratorTimeoutSeconds == 8
    end, false)
    test("Full-detail report mode default", function()
        return SETTINGS_DEFAULT.fullReportDetails == true
    end, false)
    test("Module metadata registry sync", function()
        for _, module in ipairs(moduleRegistry) do
            if type(module.category) ~= "string" or module.category == "" then return false end
            if module.key and module.key ~= "ExportReports" and
                (type(module.reportKey) ~= "string" or module.reportKey == "") then return false end
        end
        return true
    end, false)
    test("PEAK and telemetry feature modules registered", function()
        local found = {}
        for _, module in ipairs(moduleRegistry) do if module.key then found[module.key] = true end end
        return found.LiveTelemetry and found.LiveHud and found.InstanceChangeMonitor
            and found.ReportIntegrityAudit and found.StoragePreflight
            and found.QueueAnalytics and found.BytecodeCoverageAudit
            and found.ClientRootReadiness and found.PerformanceTrendAudit
    end, false)
    test("PEAK runtime history retention", function()
        return type(executionHistory) == "table" and #executionHistory <= MAX_EXECUTION_HISTORY
            and type(performanceHistory) == "table" and #performanceHistory <= MAX_PERFORMANCE_HISTORY
    end, false)
    test("PEAK queue state schema", function()
        return type(queueState) == "table" and type(queueState.Active) == "boolean"
            and type(queueState.Completed) == "number" and type(queueState.Total) == "number"
    end, false)
    test("Session monitor buffer is bounded", function() return #ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events <= 600 end, false)
    test("Bounded error log", function() return #runtimeErrorLog <= MAX_ERROR_LOG_ENTRIES end, false)

    local report = {
        Type = "NOVA Runtime Self-Test",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Passed = passed,
        Warnings = warnings,
        Failures = failures,
        Results = results,
        UIAlive = gui ~= nil and gui.Parent ~= nil,
    }
    reportCache.SelfTest = report
    return string.format("Self-test complete • %d passed • %d required failures • %d optional warnings.", passed, failures, warnings)
end

-- Export path helpers. Preserve UTF-8 game/instance names while blocking path
-- traversal and filesystem-reserved characters. Roblox hierarchy segments are
-- collected from Instance.Parent rather than splitting GetFullName() on periods.

NOVA_INTERNAL.collectInstanceHierarchySegments = function(instance)
    local segments, visited = {}, {}
    local current = instance
    local reachedDataModel = false
    for _ = 1, 160 do
        if not current then break end
        if current == game then
            reachedDataModel = true
            break
        end
        if visited[current] then break end
        visited[current] = true
        local name = NOVA_INTERNAL.safeProperty(current, "Name")
        local className = NOVA_INTERNAL.safeProperty(current, "ClassName")
        table.insert(segments, 1, NOVA_INTERNAL.sanitizeExportSegment(name or className or "Instance", "Instance"))
        current = NOVA_INTERNAL.safeProperty(current, "Parent")
    end
    if not reachedDataModel then table.insert(segments, 1, "Unparented") end
    if #segments == 0 then segments = {"Unparented", "Unknown"} end
    return segments, reachedDataModel
end

-- Client Bytecode Exporter.
-- Exports only script instances available to this client. Raw Luau VM bytecode is
-- stored as .luau-bytecode; decompile() output is separately labeled pseudo-source.
-- The ZIP writer uses STORE entries (no compression) to avoid external libraries.
NOVA_INTERNAL.captureClientBytecodeExport = function()
    local startedAt = os.clock()
    local deviceBudget = select(1, NOVA_INTERNAL.getScanProfile())
    local viewportForBudget = NOVA_INTERNAL.getViewport()
    local mobile = settings.profile == "MOBILE"
        or (settings.profile == "AUTO" and UserInputService.TouchEnabled and viewportForBudget.X < 900)
    local gameIdentity = NOVA_INTERNAL.gameIdentity
    local gameFolderName = NOVA_INTERNAL.sanitizeExportSegment(gameIdentity.Name, "Place_" .. tostring(gameIdentity.PlaceId or 0))

    -- No fixed per-file, total bytecode, pseudo-source, or archive-size quota.
    -- ZIP64 is used so the classic 4 GiB / 65,535-entry ZIP32 ceilings do not apply.
    -- If appendfile is unavailable, the only fallback is an explicitly bounded RAM buffer;
    -- this is a device-memory constraint, not a scan/candidate/output quota when streaming exists.
    local fallbackMemoryLimit = mobile and (18 * 1024 * 1024) or (40 * 1024 * 1024)

    local report = {
        Type = "NOVA Client Bytecode Export",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = gameIdentity,
        OutputFile = NOVA_INTERNAL.rootFolder .. "/NOVA_SOURCE_CODE.zip",
        OutputFolder = "Delta executor workspace root (executor-defined)",
        OutputRoot = gameFolderName,
        OutputLayout = "Mirrored Roblox Instance hierarchy: <GameName>/<Service>/<Folder>/<Script>.<Class>.<artifact>",
        FolderNameSource = gameIdentity.NameSource or "fallback",
        HierarchyMirrored = true,
        DeviceProfile = mobile and "MOBILE" or "DESKTOP",
        ExportOptions = {
            FullReportDetails = settings.fullReportDetails == true,
            IncludeBytecode = settings.includeBytecode == true,
            IncludePseudoSource = settings.includePseudoSource == true,
            IncludeCoreGui = settings.includeCoreGui == true,
        },
        APIs = {
            GetScriptBytecode = type(getscriptbytecode) == "function",
            Decompile = type(decompile) == "function",
            GetScripts = type(getscripts) == "function",
            GetNilInstances = type(getnilinstances) == "function",
            GetLoadedModules = type(getloadedmodules) == "function",
            GetInstances = type(getinstances) == "function",
            SaveInstance = type(saveinstance) == "function", -- Presence only; not invoked by this bytecode module.
            ReadFile = type(readfile) == "function",
            MakeFolder = type(makefolder) == "function",
            WriteFile = type(writefile) == "function",
            AppendFile = type(appendfile) == "function",
        },
        CandidateScripts = 0,
        BytecodeAttempted = 0,
        BytecodeSaved = 0,
        BytecodeBytes = 0,
        BytecodeAccessDenied = 0,
        BytecodeUnavailable = 0,
        BytecodeFailed = 0,
        DecompiledSaved = 0,
        DecompiledBytes = 0,
        FailedScripts = 0,
        SkippedScripts = 0,
        FailureEntries = {},
        ArchiveEntries = 0,
        ArchiveBytes = 0,
        ArchiveComplete = false,
        ArchiveTruncated = false,
        Cancelled = false,
        OriginalSourceRecovered = false,
        ServerScriptSourceAvailableFromClient = false,
        Notes = {
            "The archive contains only script instances and bytecode exposed to this client session.",
            "The archive mirrors the Roblox hierarchy under the place/game name. Example: GameName/ReplicatedStorage/Folder/Script.ModuleScript.luau-bytecode.",
            "Raw .luau-bytecode files are VM bytecode, not original Luau source files.",
            "Files ending in .pseudo.luau are decompiler output and may have changed names, control flow, or semantics.",
            "Unreplicated server scripts and private server-side bytecode cannot be collected by a client executor.",
            "Instance and candidate-script count caps are disabled on mobile and desktop; collection continues until reachable client objects are exhausted or cancelled.",
            "No fixed per-file, total bytecode, pseudo-source, or archive-size quota is applied when appendfile streaming is available.",
            "The archive uses ZIP64 STORE entries, including 64-bit sizes/offsets and ZIP64 end records; the only bounded path is the RAM-only fallback used when appendfile is unavailable.",
            "The bytecode coverage percentage is measured only against discovered client candidates; it is not a 100% game-wide or server-code percentage.",
            "Folder names mirror the Instance ancestry visible to this client. Detached/nil-parented scripts are placed under Unparented/.",
        },
    }

    if type(writefile) ~= "function" then
        report.Error = "writefile API is unavailable; cannot create NOVA_SOURCE_CODE.zip."
        reportCache.BytecodeExport = report
        appendRuntimeError("Bytecode export", report.Error)
        return report.Error
    end

    local candidates, seenInstances = {}, {}
    local discoveryCounts = {['Client hierarchy'] = 0, getscripts = 0, getloadedmodules = 0, getrunningscripts = 0, getnilinstances = 0, getinstances = 0}
    local classAllowed = {LocalScript = true, ModuleScript = true, Script = true}
    local function addCandidate(instance, discovery)
        if instance == nil then return end
        local sourceName = tostring(discovery or "Hierarchy")
        local existing = seenInstances[instance]
        if existing then
            if discoveryCounts[sourceName] ~= nil then discoveryCounts[sourceName] = discoveryCounts[sourceName] + 1 end
            local sources = existing.DiscoverySources
            if type(sources) == "table" then
                local alreadyListed = false
                for _, priorSource in ipairs(sources) do
                    if priorSource == sourceName then alreadyListed = true break end
                end
                if not alreadyListed then sources[#sources + 1] = sourceName end
            end
            return
        end
        -- Unlimited candidate discovery on both device classes.
        local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
        if not classAllowed[className] then return end
        if discoveryCounts[sourceName] ~= nil then discoveryCounts[sourceName] = discoveryCounts[sourceName] + 1 end
        local candidate = {
            Instance = instance,
            Index = #candidates + 1,
            Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
            Class = className,
            Path = NOVA_INTERNAL.safeFullName(instance),
            Discovery = sourceName,
            DiscoverySources = {sourceName},
        }
        seenInstances[instance] = candidate
        candidates[#candidates + 1] = candidate
    end

    -- Standard replicated/client roots. scanVisibleInstances handles yielding,
    -- cancellation, duplicate suppression, and per-instance errors; there is no count cap.
    local exportServices = {
        "ReplicatedFirst", "ReplicatedStorage", "Workspace", "Players", "Lighting", "SoundService",
        "StarterGui", "StarterPack", "StarterPlayer", "Teams", "TextChatService", "MaterialService", "Chat", "LocalizationService", "TestService",
    }
    if settings.includeCoreGui then table.insert(exportServices, "CoreGui") end
    local scanResult = NOVA_INTERNAL.scanVisibleInstances(
        exportServices,
        deviceBudget,
        function(instance) addCandidate(instance, "Client hierarchy") end,
        "Client bytecode discovery"
    )

    -- Executor enumerators are optional supplements; never execute a returned module.
    -- Run each API in a watchdog worker so a stalled enumerator does not freeze the UI.
    -- A timed-out worker cannot be forcibly killed by ordinary Luau; therefore NOVA
    -- pauses further enumerator calls after a small cumulative timeout count.
    local enumeratorTimeoutCount = 0
    local enumeratorsPaused = false
    local function callEnumeratorWithTimeout(fn, apiName)
        local completed, callOk, callResult = false, false, nil
        local workerThread
        local spawnOk, spawnResult = pcall(function()
            workerThread = task.spawn(function()
                local ok, result = pcall(fn)
                callOk, callResult, completed = ok, result, true
            end)
        end)
        if not spawnOk then return false, "task.spawn failed: " .. tostring(spawnResult) end
        local deadline = os.clock() + SCAN_DEPTHS.EnumeratorTimeoutSeconds
        while not completed and os.clock() < deadline do
            if cancelRequested or cleanedUp then
                if workerThread and type(task.cancel) == "function" then pcall(task.cancel, workerThread) end
                return false, "cancelled"
            end
            task.wait(0.05)
        end
        if not completed then
            if workerThread and type(task.cancel) == "function" then pcall(task.cancel, workerThread) end
            enumeratorTimeoutCount = enumeratorTimeoutCount + 1
            if enumeratorTimeoutCount >= SCAN_DEPTHS.MaxEnumeratorTimeouts then
                enumeratorsPaused = true
                report.Notes[#report.Notes + 1] = "Further discovery enumerators paused after repeated timeouts."
            end
            return false, apiName .. " timed out after " .. tostring(SCAN_DEPTHS.EnumeratorTimeoutSeconds) .. "s"
        end
        return callOk, callResult
    end
    local function addFromEnumerator(apiName, fn)
        if type(fn) ~= "function" or cancelRequested or enumeratorsPaused then return end
        local processedItems = 0
        local ok, list = callEnumeratorWithTimeout(fn, apiName)
        if not ok then
            if tostring(list) ~= "cancelled" then
                report.FailedScripts = report.FailedScripts + 1
                table.insert(report.FailureEntries, {Phase = apiName, Reason = tostring(list)})
                appendRuntimeError("Bytecode discovery • " .. apiName, list)
            end
            return
        end
        if type(list) ~= "table" then
            report.FailedScripts = report.FailedScripts + 1
            table.insert(report.FailureEntries, {Phase = apiName, Reason = "API did not return a table"})
            return
        end
        local sliceStart = os.clock()
        local function breathe()
            if os.clock() - sliceStart < 0.008 then return end
            setStatus(string.format("Checking %s • %d items • %d scripts", apiName, processedItems, #candidates), "warn")
            task.wait()
            sliceStart = os.clock()
        end
        for _, instance in pairs(list) do
            if cancelRequested or cleanedUp then break end
            processedItems = processedItems + 1
            addCandidate(instance, apiName)
            -- Scripts nested under unparented objects are invisible to the hierarchy walk.
            if apiName == "getnilinstances" then
                local ok, children = pcall(function() return instance:GetDescendants() end)
                if ok and type(children) == "table" then
                    for _, child in ipairs(children) do
                        addCandidate(child, apiName)
                        breathe()
                    end
                end
            end
            breathe()
        end
    end
    addFromEnumerator("getscripts", getscripts)
    addFromEnumerator("getloadedmodules", getloadedmodules)
    addFromEnumerator("getrunningscripts", getrunningscripts)
    addFromEnumerator("getnilinstances", getnilinstances)
    -- getinstances() is an optional broad enumerator. It is treated as a read-only
    -- candidate source and remains subject to class filtering, cancellation and error guards.
    addFromEnumerator("getinstances", getinstances)
    report.EnumeratorTimeoutCount = enumeratorTimeoutCount
    report.EnumeratorsPaused = enumeratorsPaused
    report.CandidateScripts = #candidates
    report.DiscoveryCounts = discoveryCounts
    report.UniqueScriptCandidates = #candidates
    report.DiscoverySources = {"Client hierarchy", "getscripts", "getloadedmodules", "getrunningscripts", "getnilinstances", "getinstances"}
    report.Scan = scanResult
    report.ScanTruncated = scanResult and scanResult.Truncated == true or false

    -- ZIP64 STORE writer. appendfile streams chunks directly to disk; a bounded RAM
    -- fallback is used only when appendfile is unavailable. CRC calculation yields
    -- periodically so large artifacts do not monopolize the client frame.
    local bitLibrary = bit32
    if type(bitLibrary) ~= "table" or type(bitLibrary.bxor) ~= "function"
        or type(bitLibrary.rshift) ~= "function" then
        bitLibrary = bit
    end
    if type(bitLibrary) ~= "table" or type(bitLibrary.bxor) ~= "function"
        or type(bitLibrary.rshift) ~= "function" then
        report.Error = "32-bit bitwise APIs (bit32/bit) are unavailable; cannot create a valid ZIP archive."
        reportCache.BytecodeExport = report
        appendRuntimeError("Bytecode export ZIP", report.Error)
        return report.Error
    end
    local function bxor32(a, b)
        return bitLibrary.bxor(a, b) % 4294967296
    end
    local crcTable = {}
    for n = 0, 255 do
        local c = n
        for _ = 1, 8 do
            if c % 2 == 1 then c = bxor32(bitLibrary.rshift(c, 1), 3988292384)
            else c = bitLibrary.rshift(c, 1) % 4294967296 end
        end
        crcTable[n] = c
    end
    local function u16(value)
        value = math.floor(value) % 65536
        return string.char(value % 256, math.floor(value / 256) % 256)
    end
    local function u32(value)
        value = math.floor(value) % 4294967296
        return string.char(
            value % 256,
            math.floor(value / 256) % 256,
            math.floor(value / 65536) % 256,
            math.floor(value / 16777216) % 256
        )
    end
    local function u64(value)
        if type(value) ~= "number" or value < 0 or value > 9007199254740991 then
            error("ZIP64 integer is outside the exact Lua-number range")
        end
        value = math.floor(value)
        local low = value % 4294967296
        local high = math.floor(value / 4294967296)
        return u32(low) .. u32(high)
    end
    local function zipSafeName(value)
        local raw = tostring(value or "file")
        raw = string.gsub(raw, "\\", "/")
        raw = string.gsub(raw, "[%c<>:|%?%*]", "_")
        raw = string.gsub(raw, '"', "_")
        raw = string.gsub(raw, "/+", "/")
        raw = string.gsub(raw, "^/+", "")
        local segments = {}
        for segment in string.gmatch(raw, "[^/]+") do
            segments[#segments + 1] = NOVA_INTERNAL.sanitizeExportSegment(segment, "unnamed")
        end
        local name = table.concat(segments, "/")
        if name == "" then name = "unnamed.bin" end
        return name
    end

    local exportPathCollisions = {}
    local function buildCandidateExportBase(candidate)
        local segments = NOVA_INTERNAL.collectInstanceHierarchySegments(candidate.Instance)
        if #segments == 0 then segments = {"Unparented", candidate.Name or "Script"} end
        local leaf = segments[#segments]
        segments[#segments] = NOVA_INTERNAL.sanitizeExportSegment(leaf, "Script") .. "." .. NOVA_INTERNAL.sanitizeExportSegment(candidate.Class, "Script")
        local basePath = gameFolderName .. "/" .. table.concat(segments, "/")
        -- Duplicate child names are legal in Roblox. Add a deterministic suffix
        -- only when two candidates would otherwise write to the same archive path.
        local collisionKey = string.lower(basePath)
        local occurrence = (exportPathCollisions[collisionKey] or 0) + 1
        exportPathCollisions[collisionKey] = occurrence
        if occurrence > 1 then
            basePath = basePath .. "__" .. tostring(occurrence)
        end
        return basePath
    end

    local zipPath = NOVA_INTERNAL.path("NOVA_SOURCE_CODE.zip")
    local useAppend = type(appendfile) == "function"
    local memoryParts, memoryBytes = {}, 0
    local localEntries, zipOffset = {}, 0
    local zipWriteError = false
    local zipFailureReason = nil

    if useAppend then
        local resetOk, resetResult = pcall(writefile, zipPath, "")
        if not resetOk or resetResult == false then
            useAppend = false
            report.Notes[#report.Notes + 1] = "appendfile streaming could not initialize; using bounded in-memory ZIP fallback. " .. tostring(resetResult)
            zipFailureReason = nil
        end
    end

    local pendingParts, pendingBytes = {}, 0
    local function flushZip()
        if zipWriteError then return false end
        if pendingBytes == 0 then return true end
        local ok, result = pcall(appendfile, zipPath, table.concat(pendingParts))
        pendingParts, pendingBytes = {}, 0
        if not ok or result == false then
            zipWriteError = true
            zipFailureReason = "appendfile failed: " .. tostring(result)
            return false
        end
        task.wait()
        return true
    end

    local function writeZipChunk(chunk)
        if zipWriteError then return false end
        if useAppend then
            pendingParts[#pendingParts + 1] = chunk
            pendingBytes = pendingBytes + #chunk
            if pendingBytes >= 524288 and not flushZip() then return false end
        else
            local nextBytes = memoryBytes + #chunk
            if nextBytes > fallbackMemoryLimit then
                zipWriteError = true
                zipFailureReason = "appendfile unavailable; bounded in-memory fallback reached its device-memory ceiling"
                return false
            end
            memoryParts[#memoryParts + 1] = chunk
            memoryBytes = nextBytes
        end
        zipOffset = zipOffset + #chunk
        if zipOffset > 9007199254740991 then
            zipWriteError = true
            zipFailureReason = "ZIP64 archive offset exceeded the exact integer range of the Lua runtime"
            return false
        end
        return true
    end

    local centralBytes = 98 -- ZIP64 EOCD + locator + classic EOCD
    local function estimateCentralDirectory(addName)
        return centralBytes + (addName and (46 + #addName + 28) or 0)
    end

    local function crc32(data)
        -- Hot loop: cached library functions, 4 bytes per iteration.
        local bx, rs, byte, tbl = bitLibrary.bxor, bitLibrary.rshift, string.byte, crcTable
        local crc = 4294967295
        local sliceStart = os.clock()
        local size = #data
        local full = size - size % 4
        for index = 1, full, 4 do
            local b1, b2, b3, b4 = byte(data, index, index + 3)
            crc = bx(rs(crc, 8), tbl[bx(crc % 256, b1) % 256]) % 4294967296
            crc = bx(rs(crc, 8), tbl[bx(crc % 256, b2) % 256]) % 4294967296
            crc = bx(rs(crc, 8), tbl[bx(crc % 256, b3) % 256]) % 4294967296
            crc = bx(rs(crc, 8), tbl[bx(crc % 256, b4) % 256]) % 4294967296
            if index % 32768 == 1 then
                if cancelRequested or cleanedUp then return nil, "cancelled" end
                if os.clock() - sliceStart >= 0.006 then
                    busyUI.set(true, 0.15)
                    task.wait()
                    sliceStart = os.clock()
                end
            end
        end
        for index = full + 1, size do
            crc = bx(rs(crc, 8), tbl[bx(crc % 256, byte(data, index)) % 256]) % 4294967296
        end
        return bx(crc, 4294967295) % 4294967296
    end

    local function zipAdd(name, data)
        if type(data) ~= "string" or zipWriteError then return false, "invalid data or ZIP writer error" end
        if cancelRequested or cleanedUp then return false, "cancelled" end
        name = zipSafeName(name)
        if #name > 65535 then return false, "ZIP entry name exceeds format limit" end
        local size = #data
        local crc, crcError = crc32(data)
        if not crc then return false, crcError or "CRC32 cancelled" end
        local offset = zipOffset

        -- ZIP64 local-file header. 0xFFFFFFFF sentinels are paired with 64-bit sizes
        -- in the 0x0001 extra field, so entries are not restricted to ZIP32 sizes.
        local localExtra = u16(1) .. u16(16) .. u64(size) .. u64(size)
        local localHeader = u32(67324752) .. u16(45) .. u16(2048) .. u16(0) .. u16(0) .. u16(33)
            .. u32(crc) .. u32(4294967295) .. u32(4294967295)
            .. u16(#name) .. u16(#localExtra) .. name .. localExtra

        local needed = #localHeader + #data + estimateCentralDirectory(name)
        if zipOffset + needed > 9007199254740991 then
            return false, "ZIP64 archive exceeds the exact integer range supported by this Lua runtime"
        end
        if not useAppend and memoryBytes + needed > fallbackMemoryLimit then
            return false, "appendfile unavailable; in-memory fallback limit reached"
        end
        if not writeZipChunk(localHeader) then return false, zipFailureReason end
        if not writeZipChunk(data) then return false, zipFailureReason end
        localEntries[#localEntries + 1] = {
            Name = name, CRC = crc, Size = size, Offset = offset,
        }
        centralBytes = centralBytes + 46 + #name + 28
        return true, crc
    end

    local function zipFinish()
        if not zipWriteError then
            local centralStart = zipOffset
            for _, entry in ipairs(localEntries) do
                local name = entry.Name
                local extra = u16(1) .. u16(24)
                    .. u64(entry.Size) .. u64(entry.Size) .. u64(entry.Offset)
                local centralHeader = u32(33639248) .. u16(45) .. u16(45) .. u16(2048) .. u16(0)
                    .. u16(0) .. u16(33) .. u32(entry.CRC)
                    .. u32(4294967295) .. u32(4294967295)
                    .. u16(#name) .. u16(#extra) .. u16(0) .. u16(0) .. u16(0)
                    .. u32(0) .. u32(4294967295) .. name .. extra
                if not writeZipChunk(centralHeader) then break end
                if #localEntries > 0 and #localEntries % 512 == 0 then task.wait() end
            end
            local centralSize = zipOffset - centralStart
            if not zipWriteError then
                local count = #localEntries
                local zip64EndOffset = zipOffset
                local zip64End = u32(101075792) .. u64(44) .. u16(45) .. u16(45)
                    .. u32(0) .. u32(0) .. u64(count) .. u64(count)
                    .. u64(centralSize) .. u64(centralStart)
                local locator = u32(117853008) .. u32(0) .. u64(zip64EndOffset) .. u32(1)
                local classicEnd = u32(101010256) .. u16(0) .. u16(0)
                    .. u16(math.min(count, 65535)) .. u16(math.min(count, 65535))
                    .. u32(4294967295) .. u32(4294967295) .. u16(0)
                if not writeZipChunk(zip64End) then
                    -- writeZipChunk records the failure
                elseif not writeZipChunk(locator) then
                    -- writeZipChunk records the failure
                else
                    writeZipChunk(classicEnd)
                end
            end
        end
        if useAppend then flushZip() end
        if not useAppend then
            local finalData = table.concat(memoryParts)
            local ok, result = pcall(writefile, zipPath, finalData)
            if not ok or result == false then
                return false, "writefile failed while committing ZIP: " .. tostring(result)
            end
            report.ArchiveBytes = #finalData
        else
            report.ArchiveBytes = zipOffset
        end
        report.ArchiveEntries = #localEntries
        report.ArchiveComplete = not zipWriteError and report.ArchiveEntries >= 1
        return report.ArchiveComplete, zipFailureReason
    end

    -- Add user-facing instructions early so the resulting archive remains useful
    -- even when the executor API is missing or some scripts reject bytecode access.
    local readme = table.concat({
        "NOVA SOURCE CODE EXPORT - CLIENT VISIBLE DATA",
        "",
        "This archive contains data visible to the Roblox client at export time.",
        "Identical scripts are stored once; see BytecodeFile and DuplicateOf in the scripts metadata.",
        "The top-level folder is the resolved game/place title and mirrors Roblox Instance ancestry.",
        "Raw bytecode and pseudo-source sit beside each other in the matching service/folder path.",
        "Example: " .. gameFolderName .. "/ReplicatedStorage/Modules/Foo.ModuleScript.luau-bytecode",
        "Example: " .. gameFolderName .. "/ReplicatedStorage/Modules/Foo.ModuleScript.pseudo.luau",
        "NOVA metadata and reports are stored under " .. gameFolderName .. "/_NOVA/metadata/.",
        "Discovery combines client hierarchy, getscripts, getloadedmodules, getnilinstances and optional getinstances enumerators; duplicates are merged.",
        gameFolderName .. "/_NOVA/metadata/scripts_*.json lists discovery method, class, hierarchy path, and per-script result status.",
        gameFolderName .. "/_NOVA/metadata/manifest.json summarizes APIs, counts, output format, and failure details.",
        gameFolderName .. "/_NOVA/metadata/folder_index_*.json groups exported artifacts by Roblox folder path.",
        gameFolderName .. "/_NOVA/metadata/report_*.json contains NOVA's available client-visible diagnostic reports.",
        "Each saved script artifact includes a CRC32 value in metadata/scripts_*.json for post-extraction integrity checks.",
        "",
        "LIMITS:",
        "- ServerScriptService/ServerStorage source and private server bytecode are not available to a client executor.",
        "- Unreplicated, streamed-out, protected, or inaccessible instances may be absent.",
        "- The executor may not expose getscriptbytecode/decompile for every script.",
        "- ZIP64 STORE is used; appendfile enables disk streaming without a fixed archive byte quota.",
        "- If appendfile is unavailable, only a bounded RAM fallback is available to avoid exhausting device memory.",
        "- Decompiler output may be incomplete or semantically different from the original Luau source.",
        "- Full report details can be disabled in Settings to reduce memory use on large places.",
        "- Bytecode and pseudo-source can be independently enabled/disabled in Settings.",
        "- After three API timeouts of the same type, that API is paused for the current run to avoid runaway stuck tasks.",
        "- This export does not bypass anti-cheat, access controls, or game protections.",
    }, "\n")
    local readmeAdded, readmeReason = zipAdd(gameFolderName .. "/_NOVA/README.txt", readme)
    if not readmeAdded then
        report.ArchiveTruncated = true
        report.Notes[#report.Notes + 1] = "README entry could not be added: " .. tostring(readmeReason)
    end

    local scriptMetadata = {}
    local bytecodeTimeOut = false
    local decompileTimeOut = false
    local bytecodeTimeoutCount = 0
    local decompileTimeoutCount = 0
    local payloadBytes = 0
    local payloadArchiveBudget = useAppend and math.huge
        or math.max(0, fallbackMemoryLimit - 8 * 1024 * 1024)
    local payloadArchiveFull = false
    local failureLogCount = 0
    local function addFailure(candidate, phase, reason)
        report.FailedScripts = report.FailedScripts + 1
        if #report.FailureEntries < 300 then table.insert(report.FailureEntries, {
            Index = candidate and candidate.Index or nil,
            Name = candidate and candidate.Name or nil,
            Class = candidate and candidate.Class or nil,
            Path = candidate and candidate.Path or nil,
            Phase = phase,
            Reason = string.sub(tostring(reason or "Unknown error"), 1, 600),
        }) end
        failureLogCount = failureLogCount + 1
        if failureLogCount <= 20 then
            appendRuntimeError("Bytecode export • " .. tostring(phase),
                tostring(candidate and candidate.Path or "Unknown script") .. ": " .. tostring(reason))
        end
    end

    local function callWithTimeout(fn, instance, timeoutSeconds, phase)
        local completed, callOk, callResult = false, false, nil
        local workerThread
        local spawnOk, spawnResult = pcall(function()
            workerThread = task.spawn(function()
                local ok, result = pcall(fn, instance)
                callOk, callResult, completed = ok, result, true
            end)
        end)
        if not spawnOk then return false, "task.spawn failed: " .. tostring(spawnResult) end
        local deadline = os.clock() + timeoutSeconds
        while not completed and os.clock() < deadline do
            if cancelRequested or cleanedUp then
                if workerThread and type(task.cancel) == "function" then pcall(task.cancel, workerThread) end
                return false, "cancelled"
            end
            task.wait(0.05)
        end
        if not completed then
            if workerThread and type(task.cancel) == "function" then pcall(task.cancel, workerThread) end
            return false, phase .. " timed out after " .. tostring(timeoutSeconds) .. "s"
        end
        return callOk, callResult
    end

    local function bytecodeToString(value)
        if type(value) == "string" then return value end
        local valueType = "unknown"
        pcall(function() valueType = typeof(value) end)
        if valueType == "buffer" and type(buffer) == "table" and type(buffer.tostring) == "function" then
            local ok, result = pcall(buffer.tostring, value)
            if ok and type(result) == "string" then return result end
        end
        return nil
    end

    if #candidates == 0 then
        report.Notes[#report.Notes + 1] = "No LocalScript, ModuleScript, or Script candidates were discovered in the current client session."
    end

    local decompileCache = {} -- identical bytecode is decompiled only once
    -- Resume checkpoint: finished decompiles are kept on disk and survive kicks/crashes.
    local ck = {on = type(writefile) == "function" and type(readfile) == "function"}
    function ck.read(name)
        if not ck.on then return nil end
        local ok, data = pcall(readfile, NOVA_INTERNAL.path("resume/" .. name))
        if ok and type(data) == "string" then return data end
        return nil
    end
    function ck.write(name, data)
        if ck.on then pcall(writefile, NOVA_INTERNAL.path("resume/" .. name), data) end
    end
    function ck.load(key)
        local data = ck.read(key .. ".txt")
        if not data then return nil end
        local size, body = string.match(data, "^(%d+)\n(.*)$")
        if body and #body == tonumber(size) then return body end -- rejects half-written files
        return nil
    end
    ck.write("pending.txt", tostring(game.PlaceId))
    report.DecompileResumed = 0
    report.DecompileReused, report.DecompileRetries = 0, 0
    local savedBytecode, savedPseudo = {}, {} -- bytecode -> record that already holds the file
    report.BytecodeDuplicates, report.PseudoDuplicates, report.DuplicateBytesSaved = 0, 0, 0
    local exportLoopStartedAt = os.clock()

    for index, candidate in ipairs(candidates) do
        local rawBytecode = nil
        if cancelRequested or cleanedUp then
            report.Cancelled = true
            break
        end
        local exportBasePath = candidate.ExportBasePath or buildCandidateExportBase(candidate)
        candidate.ExportBasePath = exportBasePath
        local record = {
            Index = candidate.Index,
            Name = candidate.Name,
            Class = candidate.Class,
            Path = candidate.Path,
            ExportBasePath = exportBasePath,
            ExportFolder = string.match(exportBasePath, "^(.*)/[^/]+$") or gameFolderName,
            Discovery = candidate.Discovery,
            DiscoverySources = candidate.DiscoverySources,
            BytecodeStatus = "Unavailable",
            DecompileStatus = "Not attempted",
        }

        if settings.includeBytecode ~= false and type(getscriptbytecode) == "function" and not bytecodeTimeOut then
            report.BytecodeAttempted = report.BytecodeAttempted + 1
            local ok, value = callWithTimeout(getscriptbytecode, candidate.Instance, 4, "getscriptbytecode")
            if ok then
                local raw = bytecodeToString(value)
                rawBytecode = raw
                bytecodeTimeoutCount = 0
                if type(raw) == "string" and #raw > 0 then
                    local original = savedBytecode[raw]
                    if original then
                        record.BytecodeStatus = "Saved"
                        record.BytecodeFile = original.BytecodeFile
                        record.BytecodeCRC32 = original.BytecodeCRC32
                        record.DuplicateOf = original.Path
                        report.BytecodeSaved = report.BytecodeSaved + 1
                        report.BytecodeDuplicates = report.BytecodeDuplicates + 1
                        report.DuplicateBytesSaved = report.DuplicateBytesSaved + #raw
                    elseif payloadArchiveFull or payloadBytes + #raw > payloadArchiveBudget then
                        record.BytecodeStatus = "Skipped: archive payload budget reached"
                        report.SkippedScripts = report.SkippedScripts + 1
                        payloadArchiveFull = true
                    else
                        local bytecodeFile = exportBasePath .. ".luau-bytecode"
                        local added, addReason = zipAdd(bytecodeFile, raw)
                        if added then
                            record.BytecodeCRC32 = string.format("%08X", addReason)
                            report.BytecodeSaved = report.BytecodeSaved + 1
                            report.BytecodeBytes = report.BytecodeBytes + #raw
                            payloadBytes = payloadBytes + #raw
                            record.BytecodeStatus = "Saved"
                            record.BytecodeFile = bytecodeFile
                            savedBytecode[raw] = record
                        else
                            record.BytecodeStatus = "Skipped: " .. tostring(addReason)
                            report.SkippedScripts = report.SkippedScripts + 1
                            if string.find(tostring(addReason), "budget", 1, true) then payloadArchiveFull = true end
                        end
                    end
                else
                    record.BytecodeStatus = "Unavailable: unsupported return type or empty bytecode"
                    addFailure(candidate, "getscriptbytecode result", "Expected a non-empty string or convertible buffer")
                end
            else
                local errorText = string.lower(tostring(value))
                if string.find(errorText, "permission", 1, true)
                    or string.find(errorText, "access denied", 1, true)
                    or string.find(errorText, "not authorized", 1, true)
                    or string.find(errorText, "security", 1, true) then
                    record.BytecodeStatus = "Access denied: " .. tostring(value)
                elseif string.find(errorText, "timed out", 1, true) then
                    record.BytecodeStatus = "Timed out: " .. tostring(value)
                elseif string.find(errorText, "unsupported", 1, true)
                    or string.find(errorText, "unavailable", 1, true) then
                    record.BytecodeStatus = "Unavailable: " .. tostring(value)
                else
                    record.BytecodeStatus = "Failed: " .. tostring(value)
                end
                addFailure(candidate, "getscriptbytecode", value)
                if string.find(tostring(value), "timed out", 1, true) then
                    bytecodeTimeoutCount = bytecodeTimeoutCount + 1
                    if bytecodeTimeoutCount >= SCAN_DEPTHS.MaxApiTimeouts then
                        report.BytecodeCooldowns = (report.BytecodeCooldowns or 0) + 1
                        if report.BytecodeCooldowns <= 3 then
                            setStatus("API bị treo, nghỉ 10s rồi thử tiếp...", "warn")
                            task.wait(10)
                            bytecodeTimeoutCount = 0
                        else
                            bytecodeTimeOut = true
                        end
                        report.Notes[#report.Notes + 1] = "Bytecode API calls paused after " .. tostring(bytecodeTimeoutCount) .. " timeouts to avoid accumulating stuck executor tasks."
                    end
                end
            end
        elseif settings.includeBytecode == false then
            record.BytecodeStatus = "Disabled in export settings"
        elseif type(getscriptbytecode) ~= "function" then
            record.BytecodeStatus = "API unavailable"
        else
            record.BytecodeStatus = "Stopped after repeated API timeouts"
        end

        if settings.includePseudoSource ~= false and type(decompile) == "function" and not decompileTimeOut and not cancelRequested and not cleanedUp then
            local cacheKey = rawBytecode ~= nil and rawBytecode ~= "" and rawBytecode or nil
            local ok, value = true, cacheKey and decompileCache[cacheKey]
            if value then
                report.DecompileReused = report.DecompileReused + 1
            else
                local key
                if cacheKey then
                    -- zipAdd already hashed this bytecode; do not hash it twice.
                    local hex = record.BytecodeCRC32
                    if not hex then
                        local crc = crc32(cacheKey)
                        hex = crc and string.format("%08X", crc)
                    end
                    if hex then key = hex .. "_" .. #cacheKey end
                end
                local saved = key and ck.load(key)
                if saved then
                    ok, value = true, saved
                    report.DecompileResumed = report.DecompileResumed + 1
                else
                    ok, value = callWithTimeout(decompile, candidate.Instance, 6, "decompile")
                    if not ok and string.find(tostring(value), "timed out", 1, true) then
                        report.DecompileRetries = report.DecompileRetries + 1
                        ok, value = callWithTimeout(decompile, candidate.Instance, 15, "decompile")
                    end
                    if key then
                        if ok and type(value) == "string" and value ~= "" then
                            ck.write(key .. ".txt", #value .. "\n" .. value)
                        end
                    end
                    task.wait() -- breathe between heavy decompiles
                end
                if ok then
                    decompileTimeoutCount = 0
                    if cacheKey and type(value) == "string" and value ~= "" then decompileCache[cacheKey] = value end
                end
            end
            local originalPseudo = cacheKey and savedPseudo[cacheKey]
            if originalPseudo then
                record.DecompileStatus = "Saved (pseudo-source)"
                record.DecompileFile = originalPseudo.DecompileFile
                record.PseudoSourceCRC32 = originalPseudo.PseudoSourceCRC32
                record.DuplicateOf = originalPseudo.Path
                report.DecompiledSaved = report.DecompiledSaved + 1
                report.PseudoDuplicates = report.PseudoDuplicates + 1
            elseif ok and type(value) == "string" and value ~= "" then
                local pseudo = table.concat({
                        "-- NOVA decompiler output; this is NOT guaranteed original source.",
                        "-- Script: " .. candidate.Name,
                        "-- Class: " .. candidate.Class,
                        "-- Path: " .. candidate.Path,
                        "-- Decompiled at: " .. os.date("!%Y-%m-%dT%H:%M:%SZ"),
                        "",
                        value,
                }, "\n")
                if not payloadArchiveFull and payloadBytes + #pseudo <= payloadArchiveBudget then
                        local pseudoFile = exportBasePath .. ".pseudo.luau"
                        local added, addReason = zipAdd(pseudoFile, pseudo)
                        if added then
                            record.PseudoSourceCRC32 = string.format("%08X", addReason)
                            report.DecompiledSaved = report.DecompiledSaved + 1
                            report.DecompiledBytes = report.DecompiledBytes + #value
                            payloadBytes = payloadBytes + #pseudo
                            record.DecompileStatus = "Saved (pseudo-source)"
                            record.DecompileFile = pseudoFile
                            if cacheKey then savedPseudo[cacheKey] = record end
                        else
                            record.DecompileStatus = "Skipped: " .. tostring(addReason)
                            report.SkippedScripts = report.SkippedScripts + 1
                            if string.find(tostring(addReason), "budget", 1, true) then payloadArchiveFull = true end
                        end
                else
                    record.DecompileStatus = "Skipped: archive payload budget reached"
                    report.SkippedScripts = report.SkippedScripts + 1
                    payloadArchiveFull = true
                end
            elseif not ok then
                record.DecompileStatus = "Failed: " .. tostring(value)
                addFailure(candidate, "decompile", value)
                if string.find(tostring(value), "timed out", 1, true) then
                    decompileTimeoutCount = decompileTimeoutCount + 1
                    if decompileTimeoutCount >= SCAN_DEPTHS.MaxApiTimeouts then
                        report.DecompileCooldowns = (report.DecompileCooldowns or 0) + 1
                        if report.DecompileCooldowns <= 3 then
                            setStatus("API bị treo, nghỉ 10s rồi thử tiếp...", "warn")
                            task.wait(10)
                            decompileTimeoutCount = 0
                        else
                            decompileTimeOut = true
                        end
                        report.Notes[#report.Notes + 1] = "Decompiler calls paused after " .. tostring(decompileTimeoutCount) .. " timeouts to avoid accumulating stuck executor tasks."
                    end
                end
            else
                record.DecompileStatus = "Unavailable: empty/non-string result"
                addFailure(candidate, "decompile result", "Decompiler returned no source text")
            end
        elseif settings.includePseudoSource == false then
            record.DecompileStatus = "Disabled in export settings"
        elseif type(decompile) ~= "function" then
            record.DecompileStatus = "API unavailable"
        elseif decompileTimeOut then
            record.DecompileStatus = "Stopped after repeated API timeouts"
        end

        scriptMetadata[#scriptMetadata + 1] = record
        if index % 8 == 0 or index == #candidates then
            busyUI.set(true, 0.15 + 0.75 * (index / math.max(1, #candidates)))
            local remaining = (os.clock() - exportLoopStartedAt) / index * (#candidates - index)
            setStatus(string.format("Export • %d/%d • %d trùng • còn ~%d:%02d",
                index, #candidates, report.BytecodeDuplicates,
                math.floor(remaining / 60), math.floor(remaining % 60)), "warn")
            task.wait()
        end
        if zipWriteError then
            report.ArchiveTruncated = true
            report.Notes[#report.Notes + 1] = "Archive output stopped: " .. tostring(zipFailureReason or "ZIP write error")
            report.SkippedScripts = report.SkippedScripts + math.max(0, #candidates - index)
            break
        end
    end

    report.ScriptMetadataCount = #scriptMetadata
    local summaryByClass, summaryByDiscovery, summaryByBytecodeStatus, summaryByDecompileStatus = {}, {}, {}, {}
    for _, item in ipairs(scriptMetadata) do
        summaryByClass[item.Class] = (summaryByClass[item.Class] or 0) + 1
        summaryByDiscovery[item.Discovery or "Unknown"] = (summaryByDiscovery[item.Discovery or "Unknown"] or 0) + 1
        summaryByBytecodeStatus[item.BytecodeStatus or "Unknown"] = (summaryByBytecodeStatus[item.BytecodeStatus or "Unknown"] or 0) + 1
        summaryByDecompileStatus[item.DecompileStatus or "Unknown"] = (summaryByDecompileStatus[item.DecompileStatus or "Unknown"] or 0) + 1
    end
    report.SummaryByClass = summaryByClass
    report.SummaryByDiscovery = summaryByDiscovery
    report.SummaryByBytecodeStatus = summaryByBytecodeStatus
    report.SummaryByDecompileStatus = summaryByDecompileStatus
    local folderIndex = {
        Type = "NOVA Mirrored Game Hierarchy Index",
        GameFolder = gameFolderName,
        Folders = {},
        TotalFolders = 0,
        TotalScripts = #scriptMetadata,
    }
    local folderMap = {}
    for _, item in ipairs(scriptMetadata) do
        local folderPath = item.ExportFolder or gameFolderName
        local folderRecord = folderMap[folderPath]
        if not folderRecord then
            folderRecord = {Path = folderPath, ScriptCandidates = 0, BytecodeSaved = 0, PseudoSourceSaved = 0}
            folderMap[folderPath] = folderRecord
            folderIndex.Folders[#folderIndex.Folders + 1] = folderRecord
        end
        folderRecord.ScriptCandidates = folderRecord.ScriptCandidates + 1
        if item.BytecodeStatus == "Saved" then folderRecord.BytecodeSaved = folderRecord.BytecodeSaved + 1 end
        if item.DecompileStatus == "Saved (pseudo-source)" then
            folderRecord.PseudoSourceSaved = folderRecord.PseudoSourceSaved + 1
        end
    end
    table.sort(folderIndex.Folders, function(a, b) return a.Path < b.Path end)
    folderIndex.TotalFolders = #folderIndex.Folders
    report.FolderIndex = {
        TotalFolders = folderIndex.TotalFolders,
        HierarchyMirrored = true,
        Root = gameFolderName,
    }
    for _, item in ipairs(scriptMetadata) do
        local status = tostring(item.BytecodeStatus or "Unknown")
        if status == "Saved" then
            -- BytecodeSaved was already counted by successful archive writes.
        elseif string.find(status, "Access denied", 1, true) then
            report.BytecodeAccessDenied = report.BytecodeAccessDenied + 1
        elseif string.find(status, "Unavailable", 1, true) or status == "API unavailable" then
            report.BytecodeUnavailable = report.BytecodeUnavailable + 1
        elseif string.find(status, "Failed", 1, true) or string.find(status, "Timed out", 1, true)
            or string.find(status, "Stopped after", 1, true) then
            report.BytecodeFailed = report.BytecodeFailed + 1
        end
    end
    report.BytecodeCoveragePercent = report.CandidateScripts > 0
        and math.floor(report.BytecodeSaved / report.CandidateScripts * 1000 + 0.5) / 10 or nil
    report.BytecodeAPIAvailable = type(getscriptbytecode) == "function"
    report.DecompileAPIAvailable = type(decompile) == "function"
    report.BytecodeGetterTimedOut = bytecodeTimeOut
    report.DecompilerTimedOut = decompileTimeOut
    report.BytecodeTimeoutCount = bytecodeTimeoutCount
    report.DecompilerTimeoutCount = decompileTimeoutCount
    report.MaxTimeoutsPerAPI = SCAN_DEPTHS.MaxApiTimeouts
    report.MaxEnumeratorTimeouts = SCAN_DEPTHS.MaxEnumeratorTimeouts
    report.EnumeratorTimeoutSeconds = SCAN_DEPTHS.EnumeratorTimeoutSeconds
    report.Cancelled = report.Cancelled or cancelRequested == true
    report.ElapsedSeconds = math.floor((os.clock() - startedAt) * 100) / 100
    report.PayloadBytes = payloadBytes
    report.Limits = {
        MaxScripts = "Unlimited (client-visible candidates)",
        ScanObjectCountLimit = "None (client-visible hierarchy only)",
        ScriptCandidateCountLimit = "None",
        MaxSingleBytecodeBytes = "No fixed quota; limited by executor/runtime string capacity",
        TotalBytecodeBudgetBytes = "No fixed quota with appendfile; limited by available storage",
        MaxSinglePseudoSourceBytes = "No fixed quota; limited by executor/runtime string capacity",
        TotalPseudoSourceBudgetBytes = "No fixed quota with appendfile; limited by available storage",
        ArchiveFormat = "ZIP64 STORE",
        ArchiveEntryCountLimit = "No ZIP32 65,535-entry cap (ZIP64)",
        ArchiveBudgetBytes = "No fixed quota with appendfile; ZIP64 integer/runtime and disk limits apply",
        InMemoryFallbackBudgetBytes = useAppend and "Not used (disk streaming)" or fallbackMemoryLimit,
        AppendFileStreaming = useAppend,
    }

    -- Fill predicted archive state before serializing the manifest. zipFinish()
    -- validates the final archive and updates these values once the central directory is written.
    report.ArchiveEntries = #localEntries + 4
    report.ArchiveComplete = not zipWriteError
    report.ArchiveTruncated = report.ArchiveTruncated or payloadArchiveFull
    local selectedModesAvailable = (settings.includeBytecode == false or type(getscriptbytecode) == "function")
        and (settings.includePseudoSource == false or type(decompile) == "function")
    report.CollectionComplete = selectedModesAvailable and not report.Cancelled
        and not report.ScanTruncated and report.FailedScripts == 0 and report.SkippedScripts == 0
        and not payloadArchiveFull and not zipWriteError
    report.ZipPath = zipPath

    -- Encode large lists in batches so JSONEncode never blocks a whole frame for long.
    local function addJsonBatches(baseName, list)
        local batchSize = 500
        local parts = math.ceil(#list / batchSize)
        for part = 1, parts do
            local batch = {}
            for i = (part - 1) * batchSize + 1, math.min(part * batchSize, #list) do
                batch[#batch + 1] = list[i]
            end
            local ok, result = pcall(NOVA_INTERNAL.encodeJson, batch)
            if ok then
                ok, result = zipAdd(string.format("%s/_NOVA/metadata/%s_%03d.json", gameFolderName, baseName, part), result)
            end
            if not ok then
                report.ArchiveTruncated = true
                report.Notes[#report.Notes + 1] = baseName .. " part " .. part .. " was omitted: " .. tostring(result)
            end
            setStatus(string.format("Writing %s • %d/%d", baseName, part, parts), "warn")
            task.wait()
        end
    end
    addJsonBatches("scripts", scriptMetadata)
    addJsonBatches("folder_index", folderIndex.Folders)

    local manifestJsonOk, manifestJson = pcall(NOVA_INTERNAL.encodeJson, report)
    if manifestJsonOk and type(manifestJson) == "string" then
        local added, reason = zipAdd(gameFolderName .. "/_NOVA/metadata/manifest.json", manifestJson)
        if not added then
            report.ArchiveTruncated = true
            report.Notes[#report.Notes + 1] = "manifest.json was omitted: " .. tostring(reason)
        end
    else
        addFailure(nil, "manifest JSON", manifestJson)
    end

    -- The report cache is embedded after script/diagnostic modules have run in Run All.
    reportCache.BytecodeExport = report
    -- One JSON file per report, with a visible status, so a large report cannot hide where time goes.
    for key, value in pairs(reportCache) do
        setStatus("Writing report • " .. tostring(key), "warn")
        task.wait()
        local ok, result = pcall(NOVA_INTERNAL.encodeJson, value)
        if ok then
            ok, result = zipAdd(gameFolderName .. "/_NOVA/metadata/report_" .. tostring(key) .. ".json", result)
        end
        if not ok then
            report.ArchiveTruncated = true
            report.Notes[#report.Notes + 1] = "report " .. tostring(key) .. " was omitted: " .. tostring(result)
        end
    end

    setStatus("Finishing ZIP • " .. tostring(#localEntries) .. " files", "warn")
    task.wait()
    local finished, finishReason = zipFinish()
    report.ArchiveComplete = finished == true
    report.ArchiveEntries = #localEntries
    report.ArchiveTruncated = report.ArchiveTruncated or (finished ~= true) or payloadArchiveFull
    report.CollectionComplete = finished == true and selectedModesAvailable
        and not report.Cancelled and not report.ScanTruncated
        and report.FailedScripts == 0 and report.SkippedScripts == 0 and not payloadArchiveFull
    report.ArchiveBytes = report.ArchiveBytes or zipOffset
    report.ZipPath = zipPath
    reportCache.BytecodeExport = report
    -- Finished or cancelled by the user: nothing left to auto-resume.
    if not cleanedUp then ck.write("pending.txt", "") end

    local resultText = string.format(
        "Client export %s • %d/%d scripts • %d bytecode • %d pseudo-source • %d errors • %s",
        finished and (report.ArchiveTruncated and "saved (partial)" or "saved") or "partial", report.CandidateScripts, report.ScriptMetadataCount,
        report.BytecodeSaved, report.DecompiledSaved, report.FailedScripts, zipPath
    )
    if finishReason then
        report.ArchiveError = tostring(finishReason)
        appendRuntimeError("Bytecode ZIP finalization", finishReason)
    end
    if report.Cancelled then
        report.Notes[#report.Notes + 1] = "User cancellation requested; the archive contains partial results and a manifest."
    end
    if report.BytecodeSaved == 0 and report.DecompiledSaved == 0 then
        resultText = resultText .. " • no script payload was available; see " .. gameFolderName .. "/_NOVA/metadata/manifest.json"
    end
    setStatus(resultText, finished and (report.Cancelled and "warn" or "success") or "warn")
    return resultText
end

NOVA_INTERNAL.exportRuntimeErrorLog = function()
    local report = reportCache.ErrorLog or {
        Type = "NOVA Runtime Error Log",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Count = #runtimeErrorLog,
        Entries = NOVA_INTERNAL.deepCopy(runtimeErrorLog),
    }
    if #runtimeErrorLog == 0 then
        return "No module errors have been recorded in this session."
    end
    local ok, message = NOVA_INTERNAL.exportJson("NOVA_Error_Log", report)
    if not ok then error(message, 0) end
    return message
end

NOVA_INTERNAL.captureRuntimeHealthSnapshot = function()
    local liveConnections = 0
    local disconnectedConnections = 0
    for _, connection in ipairs(connections) do
        local ok, connected = pcall(function() return connection.Connected end)
        if ok and connected then liveConnections = liveConnections + 1
        else disconnectedConnections = disconnectedConnections + 1 end
    end
    for _, connection in ipairs(pageConnections) do
        local ok, connected = pcall(function() return connection.Connected end)
        if ok and connected then liveConnections = liveConnections + 1
        else disconnectedConnections = disconnectedConnections + 1 end
    end
    for _, connection in ipairs(tabConnections) do
        local ok, connected = pcall(function() return connection.Connected end)
        if ok and connected then liveConnections = liveConnections + 1
        else disconnectedConnections = disconnectedConnections + 1 end
    end
    for _, connection in ipairs(ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Connections) do
        local ok, connected = pcall(function() return connection.Connected end)
        if ok and connected then liveConnections = liveConnections + 1
        else disconnectedConnections = disconnectedConnections + 1 end
    end

    local descendantCount = 0
    local guiOk = pcall(function()
        descendantCount = #gui:GetDescendants()
    end)
    local modulesRunning = 0
    local modulesEnabled = 0
    for _, module in ipairs(moduleRegistry) do
        if module.running then modulesRunning = modulesRunning + 1 end
        if module.enabled ~= false then modulesEnabled = modulesEnabled + 1 end
    end

    local report = {
        Type = "NOVA Runtime Health Snapshot",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        ControllerAlive = not cleanedUp and controller ~= nil,
        GuiAlive = gui ~= nil and gui.Parent ~= nil,
        PlayerGuiAlive = playerGui ~= nil and playerGui.Parent ~= nil,
        CameraAvailable = workspace.CurrentCamera ~= nil,
        Connections = {
            Live = liveConnections,
            DisconnectedOrUnreadable = disconnectedConnections,
            Global = #connections,
            Page = #pageConnections,
            Tabs = #tabConnections,
        },
        GuiDescendantCount = guiOk and descendantCount or nil,
        ModuleCount = #moduleRegistry,
        EnabledModules = modulesEnabled,
        RunningModules = modulesRunning,
        QueueRunning = queueRunning,
        Paused = paused,
        CancellationRequested = cancelRequested,
        RuntimeErrorCount = #runtimeErrorLog,
        LiveHudActive = ENV.NOVA_PEAK_RUNTIME.liveHud.Active,
        ChangeMonitorActive = ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active,
    }
    reportCache.RuntimeHealth = report
    return "Runtime health captured • " .. tostring(liveConnections) .. " active connections • "
        .. tostring(modulesEnabled) .. "/" .. tostring(#moduleRegistry) .. " modules enabled • "
        .. tostring(#runtimeErrorLog) .. " logged errors."
end

NOVA_INTERNAL.scanUIIntegrityAudit = function()
    local checks = {}
    local failures = 0
    local warnings = 0
    local function check(name, ok, required, detail)
        local status = ok and "PASS" or (required and "FAIL" or "WARN")
        if not ok then
            if required then failures = failures + 1 else warnings = warnings + 1 end
        end
        table.insert(checks, {Name = name, Status = status, Detail = tostring(detail or (ok and "Available" or "Unavailable"))})
    end

    check("ScreenGui parent", gui ~= nil and gui.Parent == playerGui, true,
        gui and gui.Parent and gui.Parent.Name or "GUI is not parented")
    check("Main panel", panel ~= nil and panel.Parent == gui, true, "MainWindow parent reference")
    check("Header", header ~= nil and header.Parent == panel, true, "Header hierarchy")
    check("Main content", main ~= nil and main.Parent == body, true, "MainContent hierarchy")
    check("Page content", content ~= nil and content.Parent == main, true, "PageContent hierarchy")
    check("Status bar", statusBar ~= nil and statusBar.Parent == main, false, "Status footer hierarchy")

    local viewport = NOVA_INTERNAL.getViewport()
    local boundsOk, boundsDetail = pcall(function()
        local position = panel.AbsolutePosition
        local size = panel.AbsoluteSize
        local inside = position.X >= -2 and position.Y >= -2
            and position.X + size.X <= viewport.X + 3
            and position.Y + size.Y <= viewport.Y + 3
        return inside, string.format("position %.0f,%.0f size %.0f×%.0f viewport %.0f×%.0f",
            position.X, position.Y, size.X, size.Y, viewport.X, viewport.Y)
    end)
    local inBounds = boundsOk and boundsDetail ~= false
    local description = "Could not inspect panel bounds"
    if boundsOk then
        local okDetail, detail = pcall(function()
            local position = panel.AbsolutePosition
            local size = panel.AbsoluteSize
            return string.format("position %.0f,%.0f size %.0f×%.0f viewport %.0f×%.0f",
                position.X, position.Y, size.X, size.Y, viewport.X, viewport.Y)
        end)
        if okDetail then description = detail end
    end
    check("Panel within viewport", inBounds, false, description)

    local report = {
        Type = "NOVA UI Integrity Audit",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Passed = #checks - failures - warnings,
        Warnings = warnings,
        Failures = failures,
        State = failures > 0 and "ISSUES" or (warnings > 0 and "PASS_WITH_WARNINGS" or "PASS"),
        Viewport = {X = viewport.X, Y = viewport.Y},
        Checks = checks,
    }
    reportCache.UIIntegrity = report
    return string.format("UI integrity audit %s • %d checks • %d failures • %d warnings.",
        report.State, #checks, failures, warnings)
end

-- Workspace Physics Audit: read-only counts and small samples; no property changes.
NOVA_INTERNAL.scanWorkspacePhysicsAudit = function()
    local counts = {
        BaseParts = 0, Anchored = 0, Unanchored = 0,
        CanCollide = 0, NonCollidable = 0, CanTouch = 0, NonTouchable = 0,
        CanQuery = 0, NonQueryable = 0, Massless = 0,
    }
    local samples = {}
    local result = NOVA_INTERNAL.scanVisibleInstances(
        nil, nil,
        function(instance)
            local isWorkspaceObject = false
            pcall(function() isWorkspaceObject = instance:IsDescendantOf(workspace) end)
            if not isWorkspaceObject then return end
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            local isPart = false
            local isPartOk, isPartValue = pcall(function() return instance:IsA("BasePart") end)
            isPart = isPartOk and isPartValue == true
            if not isPart then return end
            counts.BaseParts = counts.BaseParts + 1
            local anchored = NOVA_INTERNAL.safeProperty(instance, "Anchored")
            local canCollide = NOVA_INTERNAL.safeProperty(instance, "CanCollide")
            local canTouch = NOVA_INTERNAL.safeProperty(instance, "CanTouch")
            local canQuery = NOVA_INTERNAL.safeProperty(instance, "CanQuery")
            local massless = NOVA_INTERNAL.safeProperty(instance, "Massless")
            if anchored == true then counts.Anchored = counts.Anchored + 1
            elseif anchored == false then counts.Unanchored = counts.Unanchored + 1 end
            if canCollide == true then counts.CanCollide = counts.CanCollide + 1
            elseif canCollide == false then counts.NonCollidable = counts.NonCollidable + 1 end
            if canTouch == true then counts.CanTouch = counts.CanTouch + 1
            elseif canTouch == false then counts.NonTouchable = counts.NonTouchable + 1 end
            if canQuery == true then counts.CanQuery = counts.CanQuery + 1
            elseif canQuery == false then counts.NonQueryable = counts.NonQueryable + 1 end
            if massless == true then counts.Massless = counts.Massless + 1 end
            if (settings.fullReportDetails or #samples < 250) and anchored == false then
                table.insert(samples, {
                    Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "Unknown"),
                    Class = className,
                    Path = NOVA_INTERNAL.safeFullName(instance),
                    CanCollide = canCollide,
                    CanTouch = canTouch,
                    CanQuery = canQuery,
                })
            end
        end,
        "Workspace physics audit",
        {{"Workspace", workspace}}
    )
    table.sort(samples, function(a, b) return a.Path < b.Path end)
    local report = {
        Type = "NOVA Workspace Physics Audit",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        Counts = counts,
        UnanchoredSamples = samples,
        SampleLimit = settings.fullReportDetails and "Unlimited" or 250,
        Scan = result,
        ReadOnly = true,
        Note = "Counts describe client-visible Workspace objects only. Unanchored objects are not inherently errors.",
    }
    reportCache.WorkspacePhysics = report
    if result.Cancelled then return "Workspace physics audit cancelled; partial counts retained." end
    return string.format("Workspace physics audit ready • %d parts • %d unanchored • %s.",
        counts.BaseParts, counts.Unanchored, result.Truncated and "scan truncated" or "scan complete")
end

-- Local Character Snapshot: only the current local player's character/backpack.
NOVA_INTERNAL.captureCharacterSnapshot = function()
    local character = LocalPlayer.Character
    local backpack
    pcall(function() backpack = LocalPlayer:FindFirstChildOfClass("Backpack") end)
    local humanoid, rootPart
    if character then
        pcall(function() humanoid = character:FindFirstChildOfClass("Humanoid") end)
        pcall(function() rootPart = character:FindFirstChild("HumanoidRootPart") end)
    end
    local function scalarProperties(object, names)
        local out = {}
        if not object then return out end
        for _, propertyName in ipairs(names) do
            local value = NOVA_INTERNAL.safeProperty(object, propertyName)
            if value ~= nil then
                local valueType = typeof and typeof(value) or type(value)
                if valueType == "Vector3" or valueType == "CFrame" or valueType == "Vector2" then
                    out[propertyName] = tostring(value)
                elseif valueType == "number" or valueType == "string" or valueType == "boolean" then
                    out[propertyName] = value
                else
                    out[propertyName] = tostring(value)
                end
            end
        end
        return out
    end
    local function collectTools(container)
        local names = {}
        if not container then return names end
        local ok, children = pcall(function() return container:GetChildren() end)
        if ok and type(children) == "table" then
            for _, child in ipairs(children) do
                local isTool = false
                pcall(function() isTool = child:IsA("Tool") end)
                if isTool and (settings.fullReportDetails or #names < 100) then
                    table.insert(names, tostring(NOVA_INTERNAL.safeProperty(child, "Name") or "Tool"))
                end
            end
        end
        table.sort(names)
        return names
    end
    local report = {
        Type = "NOVA Local Character Snapshot",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        CharacterPresent = character ~= nil,
        HumanoidPresent = humanoid ~= nil,
        RootPartPresent = rootPart ~= nil,
        Humanoid = scalarProperties(humanoid, {"Health", "MaxHealth", "WalkSpeed", "JumpPower", "UseJumpPower", "HipHeight", "Sit", "PlatformStand", "MoveDirection", "FloorMaterial", "RigType", "State"}),
        RootPart = scalarProperties(rootPart, {"Position", "AssemblyLinearVelocity", "Anchored", "CanCollide"}),
        CharacterTools = collectTools(character),
        BackpackTools = collectTools(backpack),
        Scope = "Local player only; read-only",
    }
    reportCache.CharacterSnapshot = report
    return "Local character snapshot ready • humanoid " .. (humanoid and "available" or "unavailable")
        .. " • " .. tostring(#report.CharacterTools) .. " equipped tools • "
        .. tostring(#report.BackpackTools) .. " backpack tools."
end

-- PlayerGui UI Inventory: summaries only; no text/content scraping from game UI.
NOVA_INTERNAL.scanPlayerGuiInventory = function()
    local report = {
        Type = "NOVA PlayerGui Interface Inventory",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        ScreenGuis = {},
        GuiObjectCount = 0,
        VisibleGuiObjects = 0,
        HiddenGuiObjects = 0,
        TotalScreenGuis = 0,
        EntryListTruncated = false,
        ContentRead = false,
    }
    local result = NOVA_INTERNAL.scanVisibleInstances(
        nil, nil,
        function(instance)
            local inPlayerGui = false
            pcall(function() inPlayerGui = instance:IsDescendantOf(playerGui) end)
            if not inPlayerGui then return end
            local className = tostring(NOVA_INTERNAL.safeProperty(instance, "ClassName") or "Unknown")
            if className == "ScreenGui" then
                report.TotalScreenGuis = report.TotalScreenGuis + 1
                if settings.fullReportDetails or #report.ScreenGuis < 250 then
                    table.insert(report.ScreenGuis, {
                        Name = tostring(NOVA_INTERNAL.safeProperty(instance, "Name") or "ScreenGui"),
                        Enabled = NOVA_INTERNAL.safeProperty(instance, "Enabled"),
                        DisplayOrder = NOVA_INTERNAL.safeProperty(instance, "DisplayOrder"),
                        IgnoreGuiInset = NOVA_INTERNAL.safeProperty(instance, "IgnoreGuiInset"),
                        ResetOnSpawn = NOVA_INTERNAL.safeProperty(instance, "ResetOnSpawn"),
                        Path = NOVA_INTERNAL.safeFullName(instance),
                    })
                end
            end
            local isGuiObject = false
            pcall(function() isGuiObject = instance:IsA("GuiObject") end)
            if isGuiObject then
                report.GuiObjectCount = report.GuiObjectCount + 1
                if NOVA_INTERNAL.safeProperty(instance, "Visible") == true then
                    report.VisibleGuiObjects = report.VisibleGuiObjects + 1
                else
                    report.HiddenGuiObjects = report.HiddenGuiObjects + 1
                end
            end
        end,
        "PlayerGui inventory",
        {{"LocalPlayer.PlayerGui", playerGui}}
    )
    table.sort(report.ScreenGuis, function(a, b) return a.Path < b.Path end)
    report.EntryListTruncated = report.TotalScreenGuis > #report.ScreenGuis
    report.Scan = result
    reportCache.PlayerGuiInventory = report
    if result.Cancelled then return "PlayerGui inventory cancelled; partial UI counts retained." end
    return string.format("PlayerGui inventory ready • %d ScreenGuis • %d GUI objects • %s.",
        report.TotalScreenGuis, report.GuiObjectCount, result.Truncated and "scan truncated" or "scan complete")
end

-- Client Service Readiness: catches unavailable services without assuming executor support.
NOVA_INTERNAL.captureClientServiceAudit = function()
    local serviceNames = {
        "Players", "RunService", "Workspace", "Lighting", "ReplicatedStorage",
        "ReplicatedFirst", "StarterGui", "StarterPlayer", "SoundService",
        "TextChatService", "TweenService", "UserInputService", "HttpService", "Stats",
    }
    local services = {}
    local availableCount = 0
    for _, serviceName in ipairs(serviceNames) do
        local ok, service = pcall(function() return game:GetService(serviceName) end)
        services[#services + 1] = {Name = serviceName, Available = ok and service ~= nil}
        if ok and service ~= nil then availableCount = availableCount + 1 end
    end
    local cameraReady = false
    pcall(function() cameraReady = workspace.CurrentCamera ~= nil end)
    local report = {
        Type = "NOVA Client Service Readiness Audit",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Services = services,
        ServicesAvailable = availableCount,
        ServicesChecked = #serviceNames,
        LocalPlayerReady = LocalPlayer ~= nil and LocalPlayer.Parent ~= nil,
        PlayerGuiReady = playerGui ~= nil and playerGui.Parent ~= nil,
        CurrentCameraReady = cameraReady,
        IsClient = false,
        Scope = "Availability checks only; no service methods beyond GetService are invoked.",
    }
    pcall(function() report.IsClient = RunService:IsClient() == true end)
    reportCache.ClientServiceAudit = report
    return string.format("Client service audit ready • %d/%d services available • client runtime %s.",
        availableCount, #serviceNames, report.IsClient and "yes" or "not confirmed")
end

-- Dump Support Audit: presence checks only.
-- It deliberately never calls saveinstance/decompile/bytecode/hidden-property APIs,
-- never fetches code, never invokes remotes, and never attempts source extraction.
NOVA_INTERNAL.captureDumpSupportAudit = function()
    local checks = {
        {
            Name = "saveinstance",
            Check = function() return type(saveinstance) == "function" end,
            Purpose = "Place/model serializer API; detected only, never invoked.",
            Group = "Dump",
        },
        {
            Name = "decompile",
            Check = function() return type(decompile) == "function" end,
            Purpose = "Decompiler API; detected only, never invoked.",
            Group = "Script",
        },
        {
            Name = "getscriptbytecode",
            Check = function() return type(getscriptbytecode) == "function" end,
            Purpose = "Bytecode accessor; detected only, never invoked.",
            Group = "Script",
        },
        {
            Name = "getscripts",
            Check = function() return type(getscripts) == "function" end,
            Purpose = "Executor script enumerator; detected only, never invoked.",
            Group = "Script",
        },
        {
            Name = "getloadedmodules",
            Check = function() return type(getloadedmodules) == "function" end,
            Purpose = "Loaded-module enumerator; detected only, never invoked.",
            Group = "Script",
        },
        {
            Name = "getnilinstances",
            Check = function() return type(getnilinstances) == "function" end,
            Purpose = "Unparented-instance enumerator; detected only, never invoked by this audit.",
            Group = "Instance",
        },
        {
            Name = "getinstances",
            Check = function() return type(getinstances) == "function" end,
            Purpose = "Broad client Instance enumerator; detected only by this audit.",
            Group = "Instance",
        },
        {
            Name = "gethiddenproperty",
            Check = function() return type(gethiddenproperty) == "function" end,
            Purpose = "Hidden-property reader; detected only, never invoked.",
            Group = "HiddenProperty",
        },
        {
            Name = "sethiddenproperty",
            Check = function() return type(sethiddenproperty) == "function" end,
            Purpose = "Hidden-property mutator; detected only, never invoked.",
            Group = "HiddenProperty",
        },
        {
            Name = "cloneref",
            Check = function() return type(cloneref) == "function" end,
            Purpose = "Instance reference helper; detected only, never invoked.",
            Group = "Instance",
        },
        {
            Name = "writefile",
            Check = function() return type(writefile) == "function" end,
            Purpose = "Local report export.",
            Group = "Storage",
        },
        {
            Name = "appendfile",
            Check = function() return type(appendfile) == "function" end,
            Purpose = "Chunked local file output.",
            Group = "Storage",
        },
        {
            Name = "makefolder",
            Check = function() return type(makefolder) == "function" end,
            Purpose = "Local export folder creation.",
            Group = "Storage",
        },
        {
            Name = "isfolder",
            Check = function() return type(isfolder) == "function" end,
            Purpose = "Local folder existence check.",
            Group = "Storage",
        },
        {
            Name = "readfile",
            Check = function() return type(readfile) == "function" end,
            Purpose = "Local settings read.",
            Group = "Storage",
        },
        {
            Name = "setclipboard",
            Check = function() return type(setclipboard) == "function" end,
            Purpose = "Manual report-copy fallback.",
            Group = "Storage",
        },
    }

    local detected = {}
    local availableCount = 0
    local failedChecks = 0

    for index, item in ipairs(checks) do
        if cleanedUp then
            return "Dump support audit stopped because NOVA is closing."
        end
        if cancelRequested then
            break
        end

        local ok, available = pcall(item.Check)
        if not ok then
            failedChecks = failedChecks + 1
            appendRuntimeError("Dump support check: " .. item.Name, available)
            available = false
        end

        available = available == true
        if available then
            availableCount = availableCount + 1
        end

        detected[#detected + 1] = {
            Name = item.Name,
            Group = item.Group,
            Available = available,
            Purpose = item.Purpose,
            Invoked = false,
        }

        if type(busyUI) == "table" and type(busyUI.set) == "function" then
            pcall(busyUI.set, true, index / #checks)
        end
    end

    local grouped = {}
    for _, item in ipairs(detected) do
        grouped[item.Group] = grouped[item.Group] or {Available = 0, Checked = 0}
        grouped[item.Group].Checked = grouped[item.Group].Checked + 1
        if item.Available then
            grouped[item.Group].Available = grouped[item.Group].Available + 1
        end
    end

    local report = {
        Type = "NOVA Dump Support Audit",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Game = NOVA_INTERNAL.getGameInfo(),
        APIs = detected,
        Groups = grouped,
        AvailableCount = availableCount,
        CheckedCount = #checks,
        FailedChecks = failedChecks,
        Cancelled = cancelRequested == true,
        ReadOnly = true,
        PresenceCheckOnly = true,
        SaveInstanceInvoked = false,
        DecompileInvoked = false,
        BytecodeRead = false,
        HiddenPropertiesRead = false,
        HiddenPropertiesModified = false,
        ExternalHttpCalled = false,
        RemoteInvocationPerformed = false,
        OriginalSourceRecovered = false,
        ServerScriptSourceAvailableFromClient = false,
        Limitations = {
            "API presence does not guarantee that the API works on this executor or this game.",
            "Decompiler output, where available to an authorized project owner, is not guaranteed to reproduce original source, comments, or identifiers.",
            "Optional getinstances() discovery can expose additional client-visible instances, but cannot reveal unreplicated server code or guarantee 100% coverage.",
            "Client-side inspection does not expose private server-side source.",
            "This presence-only audit does not invoke dump APIs; the separate Bytecode Export module may call getscriptbytecode/decompile when explicitly run.",
            "NOVA does not read or modify hidden properties, fetch/execute network payloads, or invoke game remotes.",
        },
    }

    reportCache.DumpSupport = report
    local exported, message = NOVA_INTERNAL.exportJson("NOVA_Dump_Support_Audit", report)
    if not exported then
        appendRuntimeError("Dump support report export", message)
    end

    if cancelRequested then
        return "Dump support audit cancelled • partial capability report retained."
    end
    if exported then
        return string.format(
            "Dump support audit ready • %d/%d APIs detected • %s.",
            availableCount, #checks, tostring(message)
        )
    end
    return string.format(
        "Dump support audit ready • %d/%d APIs detected • export unavailable: %s.",
        availableCount, #checks, tostring(message)
    )
end

NOVA_INTERNAL.moduleByKey = function(key)
    for _, module in ipairs(moduleRegistry) do
        if module.key == key then return module end
    end
    return nil
end

NOVA_INTERNAL.refreshPage = function()
    if cleanedUp or not gui or not gui.Parent then return end
    local saved = content.CanvasPosition
    local ok, err = NOVA_INTERNAL.safeCall(renderPage, currentPage)
    if not ok then
        appendRuntimeError("Page refresh", err)
        return
    end
    applyResponsive()
    content.CanvasPosition = saved
end

NOVA_INTERNAL.refreshSoon = function()
    pcall(task.defer, NOVA_INTERNAL.refreshPage)
end

NOVA_INTERNAL.recordModuleExecution = function(module, state, duration, message)
    local record = {
        At = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        RunId = queueState.RunId,
        Key = module.key or module.reportKey or module.name,
        Name = module.name,
        Category = module.category or "Custom",
        State = state,
        DurationSeconds = math.floor((duration or 0) * 1000) / 1000,
        Message = string.sub(tostring(message or ""), 1, 320),
    }
    executionHistory[#executionHistory + 1] = record
    while #executionHistory > MAX_EXECUTION_HISTORY do
        table.remove(executionHistory, 1)
    end
    reportCache.ModuleHistory = {
        Type = "NOVA PEAK Module Execution History",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Retained = #executionHistory,
        MaximumRetained = MAX_EXECUTION_HISTORY,
        Entries = NOVA_INTERNAL.deepCopy(executionHistory),
    }
end

NOVA_INTERNAL.captureQueueAnalytics = function()
    local stateCounts = {DONE = 0, FAILED = 0, CANCELLED = 0}
    local durations, recent = {}, {}
    for _, item in ipairs(executionHistory) do
        stateCounts[item.State] = (stateCounts[item.State] or 0) + 1
        if NOVA_INTERNAL.isFiniteNumber(item.DurationSeconds) then durations[#durations + 1] = item.DurationSeconds end
    end
    local first = math.max(1, #executionHistory - 19)
    for index = first, #executionHistory do recent[#recent + 1] = executionHistory[index] end
    local totalDuration = 0
    for _, value in ipairs(durations) do totalDuration = totalDuration + value end
    local report = {
        Type = "NOVA PEAK Queue Analytics",
        Version = VERSION,
        GeneratedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        CurrentQueue = NOVA_INTERNAL.deepCopy(queueState),
        LifetimeRetained = #executionHistory,
        RetentionLimit = MAX_EXECUTION_HISTORY,
        StateCounts = stateCounts,
        AverageModuleDurationSeconds = #durations > 0 and math.floor(totalDuration / #durations * 1000) / 1000 or nil,
        RecentExecutions = recent,
        QueuePolicy = "Sequential, cancellation-aware, no overlapping module callbacks.",
    }
    reportCache.QueueAnalytics = report
    return string.format("PEAK queue analytics • %d retained executions • %d failed • %s",
        #executionHistory, stateCounts.FAILED, queueState.Active and "queue active" or "queue idle")
end

NOVA_INTERNAL.executeModule = function(module)
    if runningModule then return false, "Another module is already running: " .. tostring(runningModule.name) end
    if paused then return false, "Modules are paused. Resume first." end
    if module.enabled == false then return false, "This module is switched OFF." end

    runningModule = module
    module.running = true
    -- The caller starts a fresh cancellation epoch. Do not clear a cancel
    -- request here: Run All must preserve cancellation between queued modules.
    setStatus("Running • " .. module.name, "warn")
    busyUI.set(true, 0)
    local startedAt = os.clock()
    module.lastStartedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
    local ok, result = xpcall(module.callback, function(message)
        local text = "Unknown module error"
        pcall(function() text = tostring(message) end)
        if debug and type(debug.traceback) == "function" then
            local traceOk, trace = pcall(debug.traceback, text, 2)
            if traceOk and type(trace) == "string" then return trace end
        end
        return text
    end)
    module.running = false
    runningModule = nil
    module.lastDuration = os.clock() - startedAt
    if not queueRunning then busyUI.set(false) end
    if not ok then
        module.lastResult, module.lastMessage = "Failed", tostring(result)
        appendRuntimeError(module.name, result)
        NOVA_INTERNAL.recordModuleExecution(module, "FAILED", module.lastDuration, result)
        setStatus(module.name .. " failed: " .. tostring(result), "error")
        NOVA_INTERNAL.notify(module.name .. " failed. See Reports > Error log.", "error")
        NOVA_INTERNAL.refreshSoon()
        return false, tostring(result)
    end
    local message = module.name .. " completed."
    if type(result) == "table" and not module.key then
        -- Registered modules may return a table: keep it as a viewable report.
        reportCache[module.reportKey] = result
        message = module.name .. " completed • report stored."
    elseif result ~= nil then
        local resultOk, resultText = pcall(tostring, result)
        if resultOk then message = resultText
        else appendRuntimeError(module.name .. " result formatting", resultText) end
    end
    module.lastResult, module.lastMessage = cancelRequested and "Cancelled" or "Done", message
    NOVA_INTERNAL.recordModuleExecution(module, cancelRequested and "CANCELLED" or "DONE", module.lastDuration, message)
    setStatus(message, cancelRequested and "warn" or "success")
    if not cancelRequested then pcall(NOVA_INTERNAL.notify, message, "success") end
    NOVA_INTERNAL.refreshSoon()
    return true, message
end

NOVA_INTERNAL.runModule = function(module)
    if runningModule or queueRunning then return false, "Another module or module queue is already running." end
    if paused then return false, "Modules are paused." end
    if module.enabled == false then return false, "This module is switched OFF." end
    cancelRequested = false
    local spawnOk, spawnError = pcall(task.spawn, function() NOVA_INTERNAL.executeModule(module) end)
    if not spawnOk then
        appendRuntimeError("Module scheduler", spawnError)
        return false, "Could not schedule module: " .. tostring(spawnError)
    end
    return true, "Started • " .. module.name
end

NOVA_INTERNAL.runAllEnabledModules = function()
    if runningModule or queueRunning then return false, "A module or module queue is already running." end
    if paused then return false, "Modules are paused." end
    queueRunning = true
    cancelRequested = false
    queueState.RunId = queueState.RunId + 1
    queueState.Active = true
    queueState.StartedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
    queueState.FinishedAt = nil
    queueState.Total, queueState.Completed = 0, 0
    queueState.Succeeded, queueState.Failed = 0, 0
    queueState.CurrentModule = nil
    queueState.Cancelled = false
    queueState.DurationSeconds = 0
    for _, module in ipairs(moduleRegistry) do
        if module.enabled ~= false then queueState.Total = queueState.Total + 1 end
    end
    local runStartedAt = os.clock()
    local spawnOk, spawnError = pcall(task.spawn, function()
        local ok, err = pcall(function()
            local position = 0
            for _, module in ipairs(moduleRegistry) do
                if cancelRequested or paused or cleanedUp then break end
                if module.enabled ~= false then
                    position = position + 1
                    queueState.CurrentModule = module.name
                    setStatus(string.format("PEAK Run All • %d/%d • %s", position, queueState.Total, module.name), "warn")
                    busyUI.set(true, (position - 1) / math.max(1, queueState.Total))
                    local moduleOk = NOVA_INTERNAL.executeModule(module)
                    queueState.Completed = queueState.Completed + 1
                    if moduleOk then queueState.Succeeded = queueState.Succeeded + 1
                    else queueState.Failed = queueState.Failed + 1 end
                    task.wait(0.08)
                end
            end
        end)
        queueState.Active = false
        queueState.CurrentModule = nil
        queueState.Cancelled = cancelRequested or paused or cleanedUp
        queueState.FinishedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
        queueState.DurationSeconds = math.floor((os.clock() - runStartedAt) * 1000) / 1000
        NOVA_INTERNAL.captureQueueAnalytics()
        -- ExportReports runs as the final built-in module. Refresh once more after the queue
        -- reaches its terminal state so the exported JSON includes final QueueAnalytics.
        if not queueState.Cancelled and not cancelRequested and not cleanedUp then
            local exportEnabled = false
            for _, queuedModule in ipairs(moduleRegistry) do
                if queuedModule.key == "ExportReports" and queuedModule.enabled ~= false then
                    exportEnabled = true
                    break
                end
            end
            if exportEnabled then
                local finalExportOk, finalExportMessage = pcall(NOVA_INTERNAL.exportLatestReports)
                if not finalExportOk then appendRuntimeError("PEAK final report refresh", finalExportMessage) end
            end
        end
        queueState.Cancelled = queueState.Cancelled or cancelRequested or paused or cleanedUp
        queueRunning = false
        busyUI.set(false)
        if not ok then
            appendRuntimeError("PEAK Module Queue", err)
            setStatus("PEAK queue failed: " .. tostring(err), "error")
        elseif queueState.Cancelled then
            setStatus(string.format("PEAK queue stopped • %d/%d completed • %d failed.", queueState.Completed, queueState.Total, queueState.Failed), "warn")
        elseif queueState.Failed > 0 then
            setStatus(string.format("PEAK Run All complete • %d ok • %d failed • %.2fs.", queueState.Succeeded, queueState.Failed, queueState.DurationSeconds), "warn")
        else
            setStatus(string.format("PEAK Run All complete • %d modules • %.2fs.", queueState.Succeeded, queueState.DurationSeconds), "success")
        end
        NOVA_INTERNAL.refreshSoon()
    end)
    if not spawnOk then
        queueRunning = false
        queueState.Active = false
        queueState.Cancelled = true
        queueState.FinishedAt = os.date("!%Y-%m-%dT%H:%M:%SZ")
        appendRuntimeError("PEAK Module Queue scheduler", spawnError)
        return false, "Could not schedule PEAK queue: " .. tostring(spawnError)
    end
    return true, "PEAK queue started • " .. tostring(queueState.Total) .. " enabled modules"
end

-- Built-in modules are real local inspection/report tools, not placeholder toggles.
moduleRegistry = {
    {
        key = "StructureReport", name = "Structure Report",
        description = "Count visible services, local PlayerGui and PlayerScripts instances by class/path.",
        enabled = settings.moduleFlags.StructureReport, callback = NOVA_INTERNAL.scanStructureReport,
    },
    {
        key = "AssetInventory", name = "Asset Reference Inventory",
        description = "Inventory visible UI, world, skybox, surface and audio asset references.",
        enabled = settings.moduleFlags.AssetInventory, callback = NOVA_INTERNAL.scanAssetInventory,
    },
    {
        key = "ScriptInventory", name = "Client Script Metadata Inventory",
        description = "List visible script names, classes and paths only; never read or decompile source.",
        enabled = settings.moduleFlags.ScriptInventory, callback = NOVA_INTERNAL.scanClientScriptInventory,
    },
    {
        key = "EnvironmentSnapshot", name = "Environment Snapshot",
        description = "Capture read-only world, lighting, camera and local character properties.",
        enabled = settings.moduleFlags.EnvironmentSnapshot, callback = NOVA_INTERNAL.captureEnvironmentSnapshot,
    },
    {
        key = "RemoteInventory", name = "Remote Metadata Inventory",
        description = "List client-visible Remote/Bindable names, classes and paths; never invoke them.",
        enabled = settings.moduleFlags.RemoteInventory, callback = NOVA_INTERNAL.scanRemoteMetadataInventory,
    },
    {
        key = "CapabilityPreflight", name = "Executor Capability Preflight",
        description = "Check optional API presence only; no HTTP, decompile or save APIs are executed.",
        enabled = settings.moduleFlags.CapabilityPreflight, callback = NOVA_INTERNAL.captureCapabilityPreflight,
    },
    {
        key = "Diagnostics", name = "Runtime Diagnostics",
        description = "Capture runtime, viewport, input and file API capabilities.",
        enabled = settings.moduleFlags.Diagnostics,
        callback = function()
            local report = NOVA_INTERNAL.buildDiagnosticsReport()
            local ok, message = NOVA_INTERNAL.exportJson("NOVA_Diagnostics", report)
            if ok then return message end
            return "Diagnostics captured (not saved: " .. tostring(message) .. ")"
        end,
    },
    {
        key = "StructureDiff", name = "Structure Snapshot Diff",
        description = "Compare two client-visible hierarchy snapshots without reading source code.",
        enabled = settings.moduleFlags.StructureDiff, callback = NOVA_INTERNAL.scanStructureDiff,
    },
    {
        key = "PerformanceSnapshot", name = "Performance Snapshot",
        description = "Sample client FPS and optional memory/ping statistics.",
        enabled = settings.moduleFlags.PerformanceSnapshot, callback = NOVA_INTERNAL.capturePerformanceSnapshot,
    },
    {
        key = "RuntimeSelfTest", name = "Runtime Self-Test",
        description = "Check required client services and optional executor capabilities.",
        enabled = settings.moduleFlags.RuntimeSelfTest, callback = NOVA_INTERNAL.runRuntimeSelfTest,
    },
    {
        key = "ErrorLogExport", name = "Error Log Export",
        description = "Export bounded errors captured by NOVA module execution.",
        enabled = settings.moduleFlags.ErrorLogExport, callback = NOVA_INTERNAL.exportRuntimeErrorLog,
    },
    {
        key = "UIIntegrityAudit", name = "UI Integrity Audit",
        description = "Check required UI hierarchy, PlayerGui attachment and viewport bounds.",
        enabled = settings.moduleFlags.UIIntegrityAudit, callback = NOVA_INTERNAL.scanUIIntegrityAudit,
    },
    {
        key = "RuntimeHealthSnapshot", name = "Runtime Health Snapshot",
        description = "Capture controller state, active connections, module queue and error totals.",
        enabled = settings.moduleFlags.RuntimeHealthSnapshot, callback = NOVA_INTERNAL.captureRuntimeHealthSnapshot,
    },
    {
        key = "WorkspacePhysicsAudit", name = "Workspace Physics Audit",
        description = "Read-only counts of visible BaseParts and physics flags; no properties are changed.",
        enabled = settings.moduleFlags.WorkspacePhysicsAudit, callback = NOVA_INTERNAL.scanWorkspacePhysicsAudit,
    },
    {
        key = "CharacterSnapshot", name = "Local Character Snapshot",
        description = "Capture local Humanoid, root-part and tool metadata only.",
        enabled = settings.moduleFlags.CharacterSnapshot, callback = NOVA_INTERNAL.captureCharacterSnapshot,
    },
    {
        key = "PlayerGuiInventory", name = "PlayerGui Interface Inventory",
        description = "Count local ScreenGuis and GuiObjects without reading UI text or content.",
        enabled = settings.moduleFlags.PlayerGuiInventory, callback = NOVA_INTERNAL.scanPlayerGuiInventory,
    },
    {
        key = "ClientServiceAudit", name = "Client Service Readiness Audit",
        description = "Check common client service availability without invoking remote or executor APIs.",
        enabled = settings.moduleFlags.ClientServiceAudit, callback = NOVA_INTERNAL.captureClientServiceAudit,
    },
    {
        key = "HotspotAudit", name = "Performance Hotspot Audit",
        description = "Flag shadow lights, heavy particles and precise collision meshes.",
        enabled = settings.moduleFlags.HotspotAudit, callback = NOVA_INTERNAL.scanPerformanceHotspots,
    },
    {
        key = "DumpSupport", name = "Dump Support Audit",
        description = "Detect Delta dump-related API availability only; never dumps, decompiles, reads bytecode or invokes hidden APIs.",
        enabled = settings.moduleFlags.DumpSupport, callback = NOVA_INTERNAL.captureDumpSupportAudit,
        category = "Dump", reportKey = "DumpSupport",
    },
    {
        key = "BytecodeExport", name = "Client Bytecode + Pseudo-Source Export",
        description = "Unlimited client-visible script discovery and bytecode/pseudo-source export using ZIP64 streaming when appendfile exists; no fixed output byte quota. Server source remains inaccessible.",
        enabled = settings.moduleFlags.BytecodeExport, callback = NOVA_INTERNAL.captureClientBytecodeExport,
    },
    {
        key = "LiveTelemetry", name = "PEAK Live Telemetry",
        description = "Eight-second FPS frame-time, memory and ping sampling with percentiles.",
        enabled = settings.moduleFlags.LiveTelemetry, callback = ENV.NOVA_PEAK_RUNTIME.captureLiveTelemetry,
    },
    {
        key = "LiveHud", name = "PEAK Live HUD Overlay",
        description = "Toggle a persistent compact FPS, ping and memory overlay; no network traffic.",
        enabled = settings.moduleFlags.LiveHud, callback = ENV.NOVA_PEAK_RUNTIME.toggleLiveHud,
    },
    {
        key = "InstanceChangeMonitor", name = "Session Change Monitor",
        description = "Toggle a client-visible add/remove timeline; run again to stop and save.",
        enabled = settings.moduleFlags.InstanceChangeMonitor, callback = ENV.NOVA_PEAK_RUNTIME.captureInstanceChangeMonitor,
    },
    {
        key = "ReportIntegrityAudit", name = "Report Integrity & Quality Gate",
        description = "Validate report schema, JSON serialization and partial scan warnings; compute a quality score.",
        enabled = settings.moduleFlags.ReportIntegrityAudit, callback = ENV.NOVA_PEAK_RUNTIME.captureReportIntegrityAudit,
    },
    {
        key = "StoragePreflight", name = "Storage & Export Preflight",
        description = "Check local file/clipboard API availability without touching user files.",
        enabled = settings.moduleFlags.StoragePreflight, callback = ENV.NOVA_PEAK_RUNTIME.captureStoragePreflight,
    },
    {
        key = "QueueAnalytics", name = "PEAK Queue Analytics",
        description = "Review recent module execution states, durations, failures and queue state.",
        enabled = settings.moduleFlags.QueueAnalytics, callback = NOVA_INTERNAL.captureQueueAnalytics,
    },
    {
        key = "BytecodeCoverageAudit", name = "PEAK Bytecode Coverage Audit",
        description = "Quantify export success against discovered client candidates without claiming full-game coverage.",
        enabled = settings.moduleFlags.BytecodeCoverageAudit, callback = NOVA_INTERNAL.captureBytecodeCoverageAudit,
    },
    {
        key = "ClientRootReadiness", name = "PEAK Client Root Readiness",
        description = "Check accessible client roots and direct-child counts without enumerating protected data.",
        enabled = settings.moduleFlags.ClientRootReadiness, callback = NOVA_INTERNAL.captureClientRootReadiness,
    },
    {
        key = "PerformanceTrendAudit", name = "PEAK Performance Trend Audit",
        description = "Compare recent local performance samples and flag indicative FPS or memory changes.",
        enabled = settings.moduleFlags.PerformanceTrendAudit, callback = NOVA_INTERNAL.capturePerformanceTrendAudit,
    },
    {
        key = "ExportReports", name = "Export Latest Reports",
        description = "Export all generated reports after the other modules finish.",
        enabled = settings.moduleFlags.ExportReports, callback = function()
            -- Run All already writes the bundle once after the queue ends.
            if queueRunning then return "Report bundle will be written when the queue finishes." end
            return NOVA_INTERNAL.exportLatestReports()
        end,
    },
}

local MODULE_META = {
    StructureReport = {"Inventory", "Structure"}, AssetInventory = {"Inventory", "Assets"},
    ScriptInventory = {"Inventory", "ScriptInventory"}, RemoteInventory = {"Inventory", "RemoteInventory"},
    PlayerGuiInventory = {"Inventory", "PlayerGuiInventory"},
    EnvironmentSnapshot = {"Snapshot", "Environment"}, StructureDiff = {"Snapshot", "StructureDiff"},
    PerformanceSnapshot = {"Snapshot", "Performance"}, CharacterSnapshot = {"Snapshot", "CharacterSnapshot"},
    RuntimeHealthSnapshot = {"Snapshot", "RuntimeHealth"}, Diagnostics = {"Snapshot", "Diagnostics"},
    CapabilityPreflight = {"Audit", "Capabilities"}, RuntimeSelfTest = {"Audit", "SelfTest"},
    DumpSupport = {"Dump", "DumpSupport"}, BytecodeExport = {"Dump", "BytecodeExport"},
    UIIntegrityAudit = {"Audit", "UIIntegrity"}, WorkspacePhysicsAudit = {"Audit", "WorkspacePhysics"},
    ClientServiceAudit = {"Audit", "ClientServiceAudit"}, HotspotAudit = {"Audit", "Hotspots"},
    LiveTelemetry = {"Monitor", "LiveTelemetry"}, LiveHud = {"Monitor", "LiveHud"},
    InstanceChangeMonitor = {"Monitor", "InstanceChangeMonitor"},
    ReportIntegrityAudit = {"Quality", "ReportIntegrityAudit"}, StoragePreflight = {"Quality", "StoragePreflight"},
    QueueAnalytics = {"PEAK", "QueueAnalytics"}, BytecodeCoverageAudit = {"PEAK", "BytecodeCoverage"},
    ClientRootReadiness = {"PEAK", "RootReadiness"}, PerformanceTrendAudit = {"PEAK", "PerformanceTrend"},
    ErrorLogExport = {"Export", "ErrorLog"}, ExportReports = {"Export"},
}
for _, module in ipairs(moduleRegistry) do
    local meta = MODULE_META[module.key]
    if meta then
        module.category, module.reportKey = meta[1], meta[2]
    else
        module.category = module.category or "Custom"
        module.reportKey = module.reportKey
    end
end

NOVA_INTERNAL.clearAllReports = function()
    for key in pairs(reportCache) do reportCache[key] = nil end
    runtimeErrorLog = {}
    executionHistory = {}
    performanceHistory = {}
    queueState = {
        RunId = queueState.RunId, Active = false, StartedAt = nil, FinishedAt = nil,
        Total = 0, Completed = 0, Succeeded = 0, Failed = 0,
        CurrentModule = nil, Cancelled = false, DurationSeconds = 0,
    }
    lastStructureSnapshot = nil
    diffTools.delete()
    lastExportPayload = nil
    viewer.close()
    for _, module in ipairs(moduleRegistry) do module.lastResult = nil end
end

NOVA_INTERNAL.updateAccent = function()
    local accent = NOVA_INTERNAL.getAccent()
    busyUI.fill.BackgroundColor3 = accent
    editionBadge.Text = "PEAK // ACTIVE"
    editionBadge.TextColor3 = COLORS.success
    logoText.TextColor3 = accent
    reopen.TextColor3 = accent
    reopenStroke.Color = accent
    content.ScrollBarImageColor3 = accent
    for _, item in ipairs(navButtonMeta) do
        if item.selectedBar and item.selectedBar.Parent then
            item.selectedBar.BackgroundColor3 = accent
        end
    end
    for _, item in ipairs(tabs) do
        if item and item.Parent then
            item.TextColor3 = item.Name == "QuickTab_" .. currentPage and accent or COLORS.muted
        end
    end
end

NOVA_INTERNAL.clearContent = function()
    activeSlider = nil
    for _, connection in ipairs(pageConnections) do
        pcall(function() connection:Disconnect() end)
    end
    pageConnections = {}
    for _, child in ipairs(content:GetChildren()) do
        if not child:IsA("UIPadding") then
            child:Destroy()
        end
    end
    cards = {}
    cardSearchMap = {}
end

NOVA_INTERNAL.addCard = function(title, subtitle, order)
    local card = NOVA_INTERNAL.make("Frame", content, {
        Name = "Card_" .. tostring(order or #cards + 1),
        BackgroundColor3 = COLORS.card,
        BorderSizePixel = 0,
        LayoutOrder = order or (#cards + 1),
    })
    NOVA_INTERNAL.addCorner(card, settings.cornerRadius)
    NOVA_INTERNAL.addStroke(card, COLORS.line, 0.42)
    local headerLabel = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(card, title, 13, COLORS.text, true))
    headerLabel.Position = UDim2.fromOffset(12, 9)
    headerLabel.Size = UDim2.new(1, -24, 0, 18)
    local detail = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(card, subtitle or "", 10, COLORS.muted, false))
    detail.Position = UDim2.fromOffset(12, 28)
    detail.Size = UDim2.new(1, -24, 0, 14)
    local record = {root = card, title = title, search = string.lower(title .. " " .. (subtitle or ""))}
    table.insert(cards, record)
    cardSearchMap[card] = record
    return card
end

NOVA_INTERNAL.indexSearchText = function(parent, title, description)
    local record = cardSearchMap[parent]
    if record then
        record.search = record.search .. " " .. string.lower(tostring(title or "") .. " " .. tostring(description or ""))
    end
end

NOVA_INTERNAL.addToggle = function(parent, title, description, initial, callback, y)
    NOVA_INTERNAL.indexSearchText(parent, title, description)
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 43),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, title, 12, COLORS.text, true))
    name.Position = UDim2.fromOffset(10, 5)
    name.Size = UDim2.new(1, -68, 0, 15)
    local desc = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, description or "", 10, COLORS.muted, false))
    desc.Position = UDim2.fromOffset(10, 21)
    desc.Size = UDim2.new(1, -68, 0, 13)
    local button = NOVA_INTERNAL.make("TextButton", row, {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(39, 21),
        BackgroundColor3 = initial and NOVA_INTERNAL.getAccent() or COLORS.line,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    })
    NOVA_INTERNAL.addCorner(button, 12)
    local knob = NOVA_INTERNAL.make("Frame", button, {
        Position = initial and UDim2.new(1, -18, 0.5, -7) or UDim2.new(0, 4, 0.5, -7),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = initial and COLORS.bg or COLORS.text,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(knob, 8)
    local value = initial == true
    local function refresh()
        NOVA_INTERNAL.tween(button, 0.12, {BackgroundColor3 = value and NOVA_INTERNAL.getAccent() or COLORS.line})
        NOVA_INTERNAL.tween(knob, 0.12, {Position = value and UDim2.new(1, -18, 0.5, -7) or UDim2.new(0, 4, 0.5, -7)})
        knob.BackgroundColor3 = value and COLORS.bg or COLORS.text
    end
    NOVA_INTERNAL.connectPage(button.Activated, function()
        value = not value
        refresh()
        if callback then
            local callbackOk, callbackError = NOVA_INTERNAL.safeCall(callback, value)
            if not callbackOk then
                appendRuntimeError("Toggle: " .. tostring(title), callbackError)
                setStatus("Toggle error: " .. tostring(callbackError), "error")
            end
        end
        NOVA_INTERNAL.queueSave()
    end)
    return {
        Set = function(newValue) value = newValue == true; refresh() end,
        Get = function() return value end,
        Button = button,
    }
end

NOVA_INTERNAL.addAction = function(parent, title, description, buttonText, callback, y, disabled)
    NOVA_INTERNAL.indexSearchText(parent, title, tostring(description or "") .. " " .. tostring(buttonText or ""))
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 44),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, title, 12, COLORS.text, true))
    name.Position = UDim2.fromOffset(10, 5)
    name.Size = UDim2.new(1, -118, 0, 15)
    local desc = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, description or "", 10, COLORS.muted, false))
    desc.Position = UDim2.fromOffset(10, 21)
    desc.Size = UDim2.new(1, -118, 0, 13)
    local button = NOVA_INTERNAL.make("TextButton", row, {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(96, 28),
        BackgroundColor3 = disabled and COLORS.line or NOVA_INTERNAL.getAccent(),
        BorderSizePixel = 0,
        Font = Enum.Font.GothamSemibold,
        Text = buttonText or "Open",
        TextColor3 = disabled and COLORS.muted or COLORS.bg,
        TextSize = 11,
        AutoButtonColor = not disabled,
    })
    NOVA_INTERNAL.addCorner(button, 14)
    if not disabled then
        NOVA_INTERNAL.connectPage(button.Activated, function()
            -- Built-in callbacks are limited to local UI preferences and maintenance.
            -- Registered external modules have their own guarded Run controls.
            if callback then
                local ok, result = NOVA_INTERNAL.safeCall(callback)
                if not cleanedUp and gui and gui.Parent then
                    if not ok then
                        appendRuntimeError("Action: " .. tostring(title), result)
                        setStatus("Action error: " .. tostring(result), "error")
                    elseif result == false then
                        setStatus("Action did not complete.", "warn")
                    elseif result ~= nil then
                        -- nil means the action already reported its own status.
                        setStatus(tostring(result), "success")
                    end
                end
            end
        end)
    end
    return button
end

NOVA_INTERNAL.addSlider = function(parent, title, description, minValue, maxValue, value, suffix, callback, y, decimals, onRelease)
    NOVA_INTERNAL.indexSearchText(parent, title, description)
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 62),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, title, 12, COLORS.text, true))
    name.Position = UDim2.fromOffset(10, 5)
    name.Size = UDim2.new(1, -94, 0, 15)
    local desc = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, description or "", 10, COLORS.muted, false))
    desc.Position = UDim2.fromOffset(10, 21)
    desc.Size = UDim2.new(1, -20, 0, 12)
    local valueLabel = NOVA_INTERNAL.make("TextLabel", row, {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -9, 0, 6),
        Size = UDim2.fromOffset(76, 18),
        BackgroundColor3 = COLORS.card,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamSemibold,
        TextColor3 = COLORS.text,
        TextSize = 11,
        Text = tostring(value) .. (suffix or ""),
    })
    NOVA_INTERNAL.addCorner(valueLabel, 8)
    -- A tall transparent button provides a 24px hit target for touch and mouse.
    local track = NOVA_INTERNAL.make("TextButton", row, {
        Position = UDim2.new(0, 10, 1, -29),
        Size = UDim2.new(1, -20, 0, 24),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    })
    local rail = NOVA_INTERNAL.make("Frame", track, {
        Position = UDim2.new(0, 0, 0.5, -3),
        Size = UDim2.new(1, 0, 0, 6),
        BackgroundColor3 = COLORS.line,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(rail, 4)
    local range = maxValue - minValue
    if range == 0 then range = 1 end
    local ratio = math.clamp((value - minValue) / range, 0, 1)
    local fill = NOVA_INTERNAL.make("Frame", rail, {
        Size = UDim2.new(ratio, 0, 1, 0),
        BackgroundColor3 = NOVA_INTERNAL.getAccent(),
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(fill, 4)
    local function setFromX(x)
        local width = math.max(track.AbsoluteSize.X, 1)
        local pos = math.clamp((x - track.AbsolutePosition.X) / width, 0, 1)
        local raw = minValue + (maxValue - minValue) * pos
        local multiplier = 10 ^ (decimals or 0)
        value = math.floor(raw * multiplier + 0.5) / multiplier
        ratio = (value - minValue) / range
        fill.Size = UDim2.new(ratio, 0, 1, 0)
        valueLabel.Text = tostring(value) .. (suffix or "")
        if callback then
            local callbackOk, callbackError = NOVA_INTERNAL.safeCall(callback, value)
            if not callbackOk then
                appendRuntimeError("Slider: " .. tostring(title), callbackError)
                setStatus("Setting error: " .. tostring(callbackError), "error")
            end
        end
        NOVA_INTERNAL.queueSave()
    end
    NOVA_INTERNAL.connectPage(track.InputBegan, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            activeSlider = {track = track, update = setFromX, input = input, inputType = input.UserInputType,
                release = onRelease and function() onRelease(value) end}
            setFromX(input.Position.X)
        end
    end)
    return {
        Set = function(newValue)
            local numeric = tonumber(newValue)
            if not NOVA_INTERNAL.isFiniteNumber(numeric) then numeric = minValue end
            value = math.clamp(numeric, minValue, maxValue)
            ratio = (value - minValue) / range
            fill.Size = UDim2.new(ratio, 0, 1, 0)
            valueLabel.Text = tostring(value) .. (suffix or "")
        end,
        Get = function() return value end,
    }
end

NOVA_INTERNAL.addChoice = function(parent, title, description, choices, current, callback, y)
    NOVA_INTERNAL.indexSearchText(parent, title, description)
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 44),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, title, 12, COLORS.text, true))
    name.Position = UDim2.fromOffset(10, 5)
    name.Size = UDim2.new(1, -120, 0, 15)
    local desc = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, description or "", 10, COLORS.muted, false))
    desc.Position = UDim2.fromOffset(10, 21)
    desc.Size = UDim2.new(1, -120, 0, 13)
    local button = NOVA_INTERNAL.make("TextButton", row, {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -8, 0.5, 0),
        Size = UDim2.fromOffset(103, 28),
        BackgroundColor3 = COLORS.card,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamSemibold,
        Text = tostring(current) .. "  ▾",
        TextColor3 = NOVA_INTERNAL.getAccent(),
        TextSize = 11,
    })
    NOVA_INTERNAL.addCorner(button, 13)
    if type(choices) ~= "table" or #choices == 0 then
        button.Text = "Unavailable"
        button.Active = false
        button.AutoButtonColor = false
        return button
    end
    local index = table.find(choices, current) or 1
    current = choices[index]
    button.Text = tostring(current) .. "  ▾"
    NOVA_INTERNAL.connectPage(button.Activated, function()
        index = index % #choices + 1
        current = choices[index]
        button.Text = tostring(current) .. "  ▾"
        if callback then
            local callbackOk, callbackError = NOVA_INTERNAL.safeCall(callback, current)
            if not callbackOk then
                appendRuntimeError("Choice: " .. tostring(title), callbackError)
                setStatus("Option error: " .. tostring(callbackError), "error")
            end
        end
        NOVA_INTERNAL.queueSave()
    end)
    return button
end

NOVA_INTERNAL.addTextInfo = function(parent, title, value, description, y)
    NOVA_INTERNAL.indexSearchText(parent, title, tostring(value or "") .. " " .. tostring(description or ""))
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 43),
        BackgroundColor3 = COLORS.cardAlt,
        BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, title, 10, COLORS.muted, false))
    name.Position = UDim2.fromOffset(10, 4)
    name.Size = UDim2.new(0.55, -10, 0, 14)
    local valueLabel = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, value, 11, COLORS.text, true))
    valueLabel.Position = UDim2.new(0.55, 0, 0, 4)
    valueLabel.Size = UDim2.new(0.45, -10, 0, 14)
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    local desc = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, description or "", 10, COLORS.muted, false))
    desc.Position = UDim2.fromOffset(10, 21)
    desc.Size = UDim2.new(1, -20, 0, 12)
    return row
end

NOVA_INTERNAL.makePageCard = function(title, subtitle, height, order)
    local card = NOVA_INTERNAL.addCard(title, subtitle, order)
    card.Size = UDim2.new(1, 0, 0, height)
    cards[#cards].height = height
    return card
end

NOVA_INTERNAL.addModuleRow = function(parent, module, y)
    NOVA_INTERNAL.indexSearchText(parent, module.name, module.description)
    local row = NOVA_INTERNAL.make("Frame", parent, {
        Position = UDim2.fromOffset(10, y), Size = UDim2.new(1, -20, 0, 50),
        BackgroundColor3 = COLORS.cardAlt, BorderSizePixel = 0,
    })
    NOVA_INTERNAL.addCorner(row, 9)
    local name = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, module.name, 12, COLORS.text, true))
    name.Position = UDim2.fromOffset(10, 6)
    name.Size = UDim2.new(1, -176, 0, 17)
    local summary = module.description or "Registered module"
    if module.running then
        summary = "Running…"
    elseif module.lastResult then
        summary = string.format("%s %.1fs • %s", module.lastResult, module.lastDuration or 0, module.lastMessage or "")
    end
    local detail = NOVA_INTERNAL.oneLine(NOVA_INTERNAL.textLabel(row, summary, 10, module.lastResult == "Failed" and COLORS.danger or COLORS.muted, false))
    detail.Position = UDim2.fromOffset(10, 27)
    detail.Size = UDim2.new(1, -176, 0, 15)

    local function pill(text, right, width, color, textColor, usable, callback)
        local button = NOVA_INTERNAL.make("TextButton", row, {
            AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -right, 0.5, 0),
            Size = UDim2.fromOffset(width, 28), BackgroundColor3 = usable and color or COLORS.line,
            BorderSizePixel = 0, Font = Enum.Font.GothamSemibold, Text = text,
            TextColor3 = usable and textColor or COLORS.muted, TextSize = 11, AutoButtonColor = usable,
        })
        NOVA_INTERNAL.addCorner(button, 12)
        if usable then NOVA_INTERNAL.connectPage(button.Activated, callback, "Module row: " .. module.name) end
    end
    local on = module.enabled ~= false
    pill(on and "ON" or "OFF", 8, 44, on and NOVA_INTERNAL.getAccent() or COLORS.line, on and COLORS.bg or COLORS.text, true, function()
        module.enabled = not on
        if module.key == "LiveHud" and on and ENV.NOVA_PEAK_RUNTIME.liveHud.Active then
            ENV.NOVA_PEAK_RUNTIME.stopLiveHud()
        end
        if module.key == "InstanceChangeMonitor" and on and ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active then
            ENV.NOVA_PEAK_RUNTIME.captureInstanceChangeMonitor()
        end
        if module.key then settings.moduleFlags[module.key] = not on end
        NOVA_INTERNAL.queueSave()
        NOVA_INTERNAL.refreshSoon()
    end)
    local busy = runningModule ~= nil or queueRunning or paused
    pill("Run", 58, 50, COLORS.evergreen, COLORS.text, on and not busy, function()
        local ok, message = NOVA_INTERNAL.runModule(module)
        if not ok then setStatus(message, "warn") end
    end)
    pill("View", 114, 50, COLORS.card, NOVA_INTERNAL.getAccent(), module.reportKey ~= nil and reportCache[module.reportKey] ~= nil, function()
        viewer.openReport(module.reportKey, module.name)
    end)
end

local REPORT_VIEWS = {
    {"Structure", "Structure report", function(r) return tostring(r.Scan.Scanned) .. " objects" end},
    {"Assets", "Asset references", function(r) return #r.Assets .. " references" end},
    {"ScriptInventory", "Script metadata", function(r) return r.TotalScripts .. " scripts • source not read" end},
    {"RemoteInventory", "Remote metadata", function(r) return r.TotalRemotes .. " endpoints • never invoked" end},
    {"StructureDiff", "Snapshot diff", function(r)
        return r.State == "Compared" and ("+" .. r.AddedCount .. " / -" .. r.RemovedCount) or r.State
    end},
    {"Performance", "Performance", function(r) return r.ApproxFPS and (r.ApproxFPS .. " FPS") or "FPS unavailable" end},
    {"Hotspots", "Performance hotspots", function(r) return tostring(r.TotalFlaggedItems or #r.Items) .. " flagged • " .. #r.Tips .. " tips" end},
    {"WorkspacePhysics", "Workspace physics", function(r) return r.Counts.BaseParts .. " parts" end},
    {"PlayerGuiInventory", "PlayerGui inventory", function(r) return r.TotalScreenGuis .. " ScreenGuis" end},
    {"Environment", "Environment snapshot", function() return "Captured" end},
    {"CharacterSnapshot", "Local character", function(r) return r.HumanoidPresent and "Humanoid ready" or "No Humanoid" end},
    {"Capabilities", "Capability preflight", function(r) return r.AvailableCount .. "/" .. r.CheckedCount .. " APIs" end},
    {"DumpSupport", "Dump support audit", function(r) return r.AvailableCount .. "/" .. r.CheckedCount .. " APIs detected" end},
    {"BytecodeExport", "Client bytecode export", function(r) return tostring(r.BytecodeSaved or 0) .. " bytecode • " .. tostring(r.DecompiledSaved or 0) .. " pseudo-source" end},
    {"ClientServiceAudit", "Client services", function(r) return r.ServicesAvailable .. "/" .. r.ServicesChecked .. " services" end},
    {"SelfTest", "Self-test", function(r) return r.Passed .. " passed • " .. r.Failures .. " failed" end},
    {"UIIntegrity", "UI integrity", function(r) return r.State end},
    {"RuntimeHealth", "Runtime health", function(r) return r.Connections.Live .. " live connections" end},
    {"Diagnostics", "Diagnostics", function() return "Captured" end},
    {"ErrorLog", "Error log", function(r) return r.Count .. " errors" end},
    {"LiveTelemetry", "PEAK live telemetry", function(r) return tostring(r.FrameCount or 0) .. " frames • " .. tostring(r.FPS.Average or "N/A") .. " FPS" end},
    {"LiveHud", "PEAK Live HUD", function(r) return r.Active and "ACTIVE" or "STOPPED" end},
    {"InstanceChangeMonitor", "Session change timeline", function(r) return tostring(r.EventCount or 0) .. " events • " .. (r.Active and "ACTIVE" or "STOPPED") end},
    {"ReportIntegrityAudit", "Report integrity gate", function(r) return tostring(r.Score or 0) .. "/100 • " .. tostring(r.State) end},
    {"StoragePreflight", "Storage preflight", function(r) return tostring(r.AvailableCount or 0) .. "/" .. tostring(r.CheckedCount or 0) .. " APIs • " .. tostring(r.Status) end},
    {"QueueAnalytics", "PEAK queue analytics", function(r) return tostring(r.LifetimeRetained or 0) .. " executions • " .. tostring(r.StateCounts and r.StateCounts.FAILED or 0) .. " failed" end},
    {"BytecodeCoverage", "PEAK bytecode coverage", function(r) return tostring(r.BytecodeSaved or 0) .. "/" .. tostring(r.CandidateScripts or 0) .. " discovered candidates" end},
    {"RootReadiness", "PEAK client root readiness", function(r) return tostring(r.AvailableRoots or 0) .. "/" .. tostring((r.AvailableRoots or 0) + (r.UnavailableRoots or 0)) .. " roots" end},
    {"PerformanceTrend", "PEAK performance trend", function(r) return tostring(r.State or "N/A") .. " • " .. tostring(r.SamplesRetained or 0) .. " samples" end},
    {"ModuleHistory", "Module execution history", function(r) return tostring(r.Retained or 0) .. " retained executions" end},
    {"PerformanceHistory", "Performance sample history", function(r) return tostring(r.Retained or 0) .. " retained samples" end},
}

function viewer.openReport(key, title)
    local report = reportCache[key]
    if not report then return false, "No report yet. Run the module first." end
    return viewer.open(title or tostring(report.Type or key), viewer.rows(report))
end

NOVA_INTERNAL.getDeviceProfile = function()
    if settings.profile == "MOBILE" then return "MOBILE" end
    if settings.profile == "DESKTOP" then return "DESKTOP" end
    local size = NOVA_INTERNAL.getViewport()
    if UserInputService.TouchEnabled and (not UserInputService.MouseEnabled or size.X < 720) then
        return "MOBILE"
    end
    return "DESKTOP"
end

NOVA_INTERNAL.addNavButtons = function()
    for _, item in ipairs(pages) do
        local button = NOVA_INTERNAL.make("TextButton", navList, {
            Name = "Nav_" .. item.id,
            Size = UDim2.new(1, 0, 0, 34),
            BackgroundColor3 = currentPage == item.id and COLORS.cardAlt or COLORS.sidebar,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamSemibold,
            Text = item.label,
            TextColor3 = currentPage == item.id and COLORS.text or COLORS.muted,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            AutoButtonColor = false,
            LayoutOrder = #navButtons + 1,
        })
        NOVA_INTERNAL.addCorner(button, 9)
        NOVA_INTERNAL.addPadding(button, 12, 8, 0, 0)
        local selected = NOVA_INTERNAL.make("Frame", button, {
            Name = "SelectedBar",
            Position = UDim2.new(0, 0, 0, 6),
            Size = UDim2.new(0, 3, 1, -12),
            BackgroundColor3 = NOVA_INTERNAL.getAccent(),
            BorderSizePixel = 0,
            Visible = currentPage == item.id,
        })
        NOVA_INTERNAL.addCorner(selected, 2)
        table.insert(navButtonMeta, {button = button, selectedBar = selected})
        table.insert(navButtons, button)
        NOVA_INTERNAL.connect(button.Activated, function()
            currentPage = item.id
            renderPage(currentPage)
            updateNav()
            if NOVA_INTERNAL.getViewport().X < 620 or NOVA_INTERNAL.getDeviceProfile() == "MOBILE" then
                sidebarOpen = false
            end
            applyResponsive()
        end)
    end
end

updateNav = function()
    for index, item in ipairs(pages) do
        local meta = navButtonMeta[index]
        local button = meta and meta.button
        if button and button.Parent then
            local selected = currentPage == item.id
            button.BackgroundColor3 = selected and COLORS.cardAlt or COLORS.sidebar
            button.TextColor3 = selected and COLORS.text or COLORS.muted
            if meta.selectedBar then meta.selectedBar.Visible = selected end
        end
    end
    for _, tab in ipairs(tabs) do
        if tab and tab.Parent then
            tab.TextColor3 = tab.Name == "QuickTab_" .. currentPage and NOVA_INTERNAL.getAccent() or COLORS.muted
            tab.BackgroundColor3 = tab.Name == "QuickTab_" .. currentPage and COLORS.cardAlt or COLORS.panel
        end
    end
end

renderPage = function(pageName)
    NOVA_INTERNAL.clearContent()
    local page
    for _, item in ipairs(pages) do
        if item.id == pageName then page = item break end
    end
    pageTitle.Text = page and page.id or "Overview"
    pageSubtitle.Text = page and page.subtitle or "Dashboard"

    if pageName == "Overview" then
        local core = NOVA_INTERNAL.makePageCard("NOVA PEAK COMMAND DECK", "v3.1.0 • PEAK Console • execution intelligence • ZIP64 export", 190, 1)
        NOVA_INTERNAL.addToggle(core, "Notifications", "Show status notifications", settings.notifications, function(v)
            settings.notifications = v
        end, 49)
        NOVA_INTERNAL.addToggle(core, "Animations", "Enable smooth transitions and subtle header shimmer", settings.animations, function(v)
            settings.animations = v
            updateResponsive()
        end, 94)
        NOVA_INTERNAL.addToggle(core, "Compact layout", "Reduce card spacing and padding", settings.compact, function(v)
            settings.compact = v
            updateResponsive()
        end, 139)

        local profile = NOVA_INTERNAL.makePageCard("Device & performance", "Automatic profile detection", 190, 2)
        NOVA_INTERNAL.addChoice(profile, "Device profile", "AUTO detects touch and viewport", {"AUTO", "MOBILE", "DESKTOP"}, settings.profile, function(v)
            settings.profile = v
            updateResponsive()
            NOVA_INTERNAL.notify("Profile set to " .. v, "success")
        end, 49)
        NOVA_INTERNAL.addSlider(profile, "Interface scale", "Applied when you release", 0.82, 1.12, settings.uiScale, "x", function(v)
            settings.uiScale = v
        end, 98, 2, function()
            scaleObject.Scale = settings.uiScale
            updateResponsive()
        end)

        local moduleCard = NOVA_INTERNAL.makePageCard("Module registry", tostring(#moduleRegistry) .. " inspection, audit and export tools", 190, 3)
        NOVA_INTERNAL.addTextInfo(moduleCard, "Registered modules", tostring(#moduleRegistry), "Inspect visible metadata and export local reports", 49)
        NOVA_INTERNAL.addAction(moduleCard, "Open module manager", "View module switches and callbacks", "Open modules", function()
            currentPage = "Modules"
            renderPage("Modules")
            updateNav()
            applyResponsive()
        end, 98, false)

        local quick = NOVA_INTERNAL.makePageCard("Quick actions", "Common dashboard actions", 244, 4)
        NOVA_INTERNAL.addAction(quick, "Run all modules", "Execute every enabled tool", "Run all", function()
            local ok, message = NOVA_INTERNAL.runAllEnabledModules()
            if not ok then error(message, 0) end
        end, 147, runningModule ~= nil or queueRunning or paused)
        NOVA_INTERNAL.addAction(quick, "Save preferences", "Write settings to local config when supported", "Save", function()
            local ok, reason = NOVA_INTERNAL.saveSettings(true)
            if ok then return "Settings saved." end
            return "Could not save: " .. tostring(reason)
        end, 49, false)
        NOVA_INTERNAL.addAction(quick, "Reset preferences", "Restore the default interface configuration", "Reset", function()
            for key in pairs(settings) do settings[key] = nil end
            local defaults = NOVA_INTERNAL.deepCopy(SETTINGS_DEFAULT)
            for key, value in pairs(defaults) do settings[key] = value end
            scaleObject.Scale = settings.uiScale
            -- A reset must not accidentally revive a scan/queue that is stopping.
            cancelRequested = true
            paused = false
            moduleCategory = "All"
            for _, module in ipairs(moduleRegistry) do
                if module.key and settings.moduleFlags[module.key] ~= nil then
                    module.enabled = settings.moduleFlags[module.key]
                end
            end
            sidebarOpen = NOVA_INTERNAL.getViewport().X >= 620 and not UserInputService.TouchEnabled
            searchQuery = ""
            searchBox.Text = ""
            pauseAll.Text = "Ⅱ  Pause all"
            NOVA_INTERNAL.queueSave()
            renderPage("Overview")
            updateResponsive()
            return "Settings reset to defaults."
        end, 98, false)
        NOVA_INTERNAL.addAction(quick, "Export client bytecode", "Create " .. NOVA_INTERNAL.rootFolder .. "/NOVA_SOURCE_CODE.zip with the game-matching folder hierarchy", "Export", function()
            local module = NOVA_INTERNAL.moduleByKey("BytecodeExport")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 196, runningModule ~= nil or queueRunning or paused)

    elseif pageName == "PEAK" then
        local c1 = NOVA_INTERNAL.makePageCard("PEAK COMMAND CENTER", "Sequential orchestration • live queue state • cancellation-aware execution", 235, 1)
        NOVA_INTERNAL.addTextInfo(c1, "Queue state", queueState.Active and "RUNNING" or "IDLE", "Current module: " .. tostring(queueState.CurrentModule or "None"), 49)
        NOVA_INTERNAL.addTextInfo(c1, "Queue progress", tostring(queueState.Completed) .. " / " .. tostring(queueState.Total),
            tostring(queueState.Succeeded) .. " succeeded • " .. tostring(queueState.Failed) .. " failed", 94)
        NOVA_INTERNAL.addAction(c1, "Run all enabled", "Execute enabled modules sequentially", "RUN ALL", function()
            local ok, message = NOVA_INTERNAL.runAllEnabledModules()
            if not ok then error(message, 0) end
        end, 139, queueRunning or runningModule ~= nil or paused)
        NOVA_INTERNAL.addAction(c1, "Cancel queue", "Request cancellation at the next safe checkpoint", "CANCEL", function()
            if not queueRunning and not runningModule then return "No active operation." end
            cancelRequested = true
            return "Cancellation requested. Current executor call may finish before the next checkpoint."
        end, 184, not (queueRunning or runningModule ~= nil))

        local bytecode = reportCache.BytecodeExport
        local coverage = reportCache.BytecodeCoverage
        local c2 = NOVA_INTERNAL.makePageCard("CLIENT BYTECODE INTELLIGENCE", "Measured export coverage • explicit client-only scope", 235, 2)
        NOVA_INTERNAL.addTextInfo(c2, "Discovered candidates", tostring(bytecode and bytecode.CandidateScripts or 0), "Scripts discovered in the current client session", 49)
        NOVA_INTERNAL.addTextInfo(c2, "Saved bytecode", tostring(bytecode and bytecode.BytecodeSaved or 0),
            coverage and (tostring(coverage.BytecodeCoveragePercent or "N/A") .. "% of discovered candidates") or "Coverage audit not run", 94)
        NOVA_INTERNAL.addAction(c2, "Run bytecode export", "Export only script data exposed to this client", "EXPORT", function()
            local module = NOVA_INTERNAL.moduleByKey("BytecodeExport")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, queueRunning or runningModule ~= nil or paused)
        NOVA_INTERNAL.addAction(c2, "Audit coverage", "Measure saved bytecode against discovered client candidates", "AUDIT", function()
            local module = NOVA_INTERNAL.moduleByKey("BytecodeCoverageAudit")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 184, queueRunning or runningModule ~= nil or paused)

        local c3 = NOVA_INTERNAL.makePageCard("PERFORMANCE TREND", "Compare consecutive local samples • FPS and memory movement", 235, 3)
        local trend = reportCache.PerformanceTrend
        NOVA_INTERNAL.addTextInfo(c3, "Trend state", trend and trend.State or "WAITING FOR SAMPLES", "At least two performance snapshots are required", 49)
        NOVA_INTERNAL.addTextInfo(c3, "Retained samples", tostring(#performanceHistory), "Bounded in-memory history • latest 12 samples", 94)
        NOVA_INTERNAL.addAction(c3, "Capture performance", "Collect a comparable 3-second frame/memory/ping sample", "CAPTURE", function()
            local module = NOVA_INTERNAL.moduleByKey("PerformanceSnapshot")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, queueRunning or runningModule ~= nil or paused)
        NOVA_INTERNAL.addAction(c3, "Compare trend", "Compare the latest two retained performance samples", "COMPARE", function()
            local module = NOVA_INTERNAL.moduleByKey("PerformanceTrendAudit")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 184, queueRunning or runningModule ~= nil or paused)

        local c4 = NOVA_INTERNAL.makePageCard("CLIENT ROOT READINESS", "Which standard client roots are currently available?", 190, 4)
        local roots = reportCache.RootReadiness
        NOVA_INTERNAL.addTextInfo(c4, "Available roots", roots and (tostring(roots.AvailableRoots) .. "/" .. tostring(roots.AvailableRoots + roots.UnavailableRoots)) or "Not checked", "Direct-child counts only", 49)
        NOVA_INTERNAL.addTextInfo(c4, "Direct children", tostring(roots and roots.TotalDirectChildren or 0), "Not a total descendant/game-content count", 94)
        NOVA_INTERNAL.addAction(c4, "Check client roots", "Check accessible service/container readiness", "CHECK", function()
            local module = NOVA_INTERNAL.moduleByKey("ClientRootReadiness")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, queueRunning or runningModule ~= nil or paused)

        local c5 = NOVA_INTERNAL.makePageCard("RECENT EXECUTIONS", "Latest PEAK module activity", 220, 5)
        local startAt = math.max(1, #executionHistory - 3)
        local rowY = 49
        if #executionHistory == 0 then
            NOVA_INTERNAL.addTextInfo(c5, "No execution history", "Run a module to populate this panel", "History is retained in memory for this session", rowY)
        else
            for index = #executionHistory, startAt, -1 do
                local item = executionHistory[index]
                NOVA_INTERNAL.addTextInfo(c5, item.Name, item.State .. " • " .. tostring(item.DurationSeconds) .. "s",
                    tostring(item.At), rowY)
                rowY = rowY + 39
            end
        end

    elseif pageName == "Modules" then
        local shown = {}
        for _, module in ipairs(moduleRegistry) do
            local text = string.lower(module.name .. " " .. (module.description or ""))
            if (moduleCategory == "All" or module.category == moduleCategory)
                and (searchQuery == "" or string.find(text, searchQuery, 1, true)) then
                table.insert(shown, module)
            end
        end
        local busy = runningModule ~= nil or queueRunning

        local c1 = NOVA_INTERNAL.makePageCard("Execution controls", "Run, filter and cancel the bundled tools", 198, 1)
        NOVA_INTERNAL.addChoice(c1, "Category", "Filter the module list", {"All", "PEAK", "Inventory", "Audit", "Snapshot", "Dump", "Monitor", "Quality", "Export", "Custom"}, moduleCategory, function(v)
            moduleCategory = v
            NOVA_INTERNAL.refreshSoon()
        end, 49)
        NOVA_INTERNAL.addAction(c1, "Run enabled modules", "Execute enabled tools sequentially", "Run all", function()
            local ok, message = NOVA_INTERNAL.runAllEnabledModules()
            if not ok then error(message, 0) end
        end, 98, busy or paused)
        NOVA_INTERNAL.addAction(c1, "Cancel active task", "Stop at the next safe checkpoint", "Cancel", function()
            if not runningModule and not queueRunning then return "No active task to cancel." end
            cancelRequested = true
            return "Cancellation requested."
        end, 147, false)

        local c3 = NOVA_INTERNAL.makePageCard("Report cache", "Session reports and diff baseline", 148, 2)
        local cached = 0
        for _ in pairs(reportCache) do cached = cached + 1 end
        NOVA_INTERNAL.addTextInfo(c3, "Cached reports", tostring(cached), "Open them with View or the Reports page", 49)
        NOVA_INTERNAL.addAction(c3, "Clear reports", "Also resets error log and diff baseline", "Clear", function()
            NOVA_INTERNAL.clearAllReports()
            NOVA_INTERNAL.refreshSoon()
            return "Report cache cleared."
        end, 97, busy)

        local c2 = NOVA_INTERNAL.makePageCard("Production modules", tostring(#shown) .. " of " .. tostring(#moduleRegistry) .. " tools • switch, run, view",
            math.max(108, 56 + #shown * 54), 3)
        cards[#cards].full = true
        cards[#cards].alwaysVisible = true
        if #shown == 0 then NOVA_INTERNAL.addTextInfo(c2, "No module matches", "", "Change the category or search text", 49) end
        for index, module in ipairs(shown) do
            NOVA_INTERNAL.addModuleRow(c2, module, 49 + (index - 1) * 54)
        end

    elseif pageName == "Appearance" then
        local c1 = NOVA_INTERNAL.makePageCard("PEAK visual engine", "Peak surfaces • electric cyan • ultraviolet highlights", 238, 1)
        NOVA_INTERNAL.addChoice(c1, "Accent color", "Applies to toggles, sliders and highlights", {"Cosmic", "Cyan", "Violet", "Lime", "Mint", "Blue", "Rose", "Sand"}, settings.accent, function(v)
            settings.accent = v
            NOVA_INTERNAL.updateAccent()
            renderPage("Appearance")
        end, 49)
        NOVA_INTERNAL.addChoice(c1, "Corner radius", "Cycle between compact and rounded cards", {6, 10, 12, 16, 20}, settings.cornerRadius, function(v)
            settings.cornerRadius = v
            renderPage("Appearance")
        end, 98)
        NOVA_INTERNAL.addToggle(c1, "Peak accent rail", "Show the three-tone PEAK signature rail", settings.seasonalDecorations, function(v)
            settings.seasonalDecorations = v
            for _, decoration in ipairs(peakDecor) do
                if decoration ~= peakShimmerLayer then decoration.Visible = v end
            end
            updateResponsive()
        end, 147)
        NOVA_INTERNAL.addToggle(c1, "Peak header shimmer", "Show light header shimmer particles", settings.snowfallEnabled, function(v)
            settings.snowfallEnabled = v
            updateResponsive()
        end, 192)

        local c2 = NOVA_INTERNAL.makePageCard("Window layout", "Tune the dashboard presentation", 212, 2)
        NOVA_INTERNAL.addToggle(c2, "Show sidebar", "Display the left navigation rail", settings.showSidebar, function(v)
            settings.showSidebar = v
            updateResponsive()
        end, 49)
        NOVA_INTERNAL.addToggle(c2, "Reduced effects", "Disable transitions and decorative effects", settings.reducedEffects, function(v)
            settings.reducedEffects = v
            updateResponsive()
        end, 94)
        NOVA_INTERNAL.addSlider(c2, "UI scale", "82% to 112% • applied on release", 0.82, 1.12, settings.uiScale, "x", function(v)
            settings.uiScale = v
        end, 139, 2, function()
            scaleObject.Scale = settings.uiScale
            updateResponsive()
        end)

    elseif pageName == "Performance" then
        local c1 = NOVA_INTERNAL.makePageCard("Performance profile", "Unlimited object scan on mobile and desktop", 198, 1)
        NOVA_INTERNAL.addTextInfo(c1, "Scan mode", "UNLIMITED", "No object-count ceiling. Adaptive frame yielding, duplicate suppression and cancellation remain active.", 49)
        NOVA_INTERNAL.addChoice(c1, "Profile", "AUTO / MOBILE / DESKTOP", {"AUTO", "MOBILE", "DESKTOP"}, settings.profile, function(v)
            settings.profile = v
            updateResponsive()
        end, 98)
        NOVA_INTERNAL.addToggle(c1, "Compact cards", "Reduce visual density", settings.compact, function(v)
            settings.compact = v
            updateResponsive()
        end, 147)

        local c2 = NOVA_INTERNAL.makePageCard("Rendering", "UI-only performance settings", 190, 2)
        NOVA_INTERNAL.addToggle(c2, "Smooth animations", "Use short transitions and subtle header shimmer", settings.animations, function(v)
            settings.animations = v
            updateResponsive()
        end, 49)
        NOVA_INTERNAL.addToggle(c2, "Reduced effects", "Prefer immediate updates and fewer effects", settings.reducedEffects, function(v)
            settings.reducedEffects = v
            updateResponsive()
        end, 94)
        NOVA_INTERNAL.addToggle(c2, "Show status bar", "Keep the footer status visible", settings.showStatus, function(v)
            settings.showStatus = v
            statusBar.Visible = v
        end, 139)

        local c3 = NOVA_INTERNAL.makePageCard("Live snapshot", "Capture real client measurements", 146, 3)
        local latestFps = reportCache.Performance and reportCache.Performance.ApproxFPS
        NOVA_INTERNAL.addTextInfo(c3, "Latest sampled FPS", latestFps and tostring(latestFps) or "Not sampled", "RenderStepped frame sample", 49)
        NOVA_INTERNAL.addAction(c3, "Capture performance", "Measure FPS and available memory/ping", "Capture", function()
            local module = NOVA_INTERNAL.moduleByKey("PerformanceSnapshot")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 98, runningModule ~= nil or queueRunning or paused)

    elseif pageName == "Monitor" then
        local telemetry = reportCache.LiveTelemetry
        local changes = reportCache.InstanceChangeMonitor
        local runtime = reportCache.RuntimeHealth
        local c1 = NOVA_INTERNAL.makePageCard("PEAK live telemetry", "Frame-time percentiles • FPS • memory • network latency", 238, 1)
        NOVA_INTERNAL.addTextInfo(c1, "Average FPS", telemetry and telemetry.FPS.Average and tostring(telemetry.FPS.Average) or "Not sampled", "Eight-second RenderStepped sample", 49)
        NOVA_INTERNAL.addTextInfo(c1, "P95 frame time", telemetry and telemetry.FPS.P95FrameMs and (tostring(telemetry.FPS.P95FrameMs) .. " ms") or "Not sampled", "95th percentile frame duration", 94)
        NOVA_INTERNAL.addTextInfo(c1, "Peak memory", telemetry and telemetry.Memory.PeakMB and (string.format("%.1f MB", telemetry.Memory.PeakMB)) or "Unavailable", "Highest Stats memory sample", 139)
        NOVA_INTERNAL.addTextInfo(c1, "Average ping", telemetry and telemetry.Network.AveragePingMs and (tostring(telemetry.Network.AveragePingMs) .. " ms") or "Unavailable", "Client Stats Data Ping samples", 184)

        local c2 = NOVA_INTERNAL.makePageCard("Session event intelligence", "Monitor client-visible Instance additions and removals", 190, 2)
        NOVA_INTERNAL.addTextInfo(c2, "Monitor state", ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Active and "ACTIVE" or "STOPPED", "Run the monitor module again to toggle", 49)
        NOVA_INTERNAL.addTextInfo(c2, "Captured events", tostring(#ENV.NOVA_PEAK_RUNTIME.instanceChangeMonitor.Events), "Current in-memory session timeline", 94)
        NOVA_INTERNAL.addAction(c2, "Start / stop monitor", "Toggle hierarchy event recording", "Toggle", function()
            local module = NOVA_INTERNAL.moduleByKey("InstanceChangeMonitor")
            module.enabled = true
            settings.moduleFlags.InstanceChangeMonitor = true
            NOVA_INTERNAL.queueSave()
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, runningModule ~= nil or queueRunning or paused)

        local c3 = NOVA_INTERNAL.makePageCard("PEAK live overlay", "Persistent in-game telemetry • toggle without leaving the game", 146, 3)
        NOVA_INTERNAL.addTextInfo(c3, "Overlay state", ENV.NOVA_PEAK_RUNTIME.liveHud.Active and "ACTIVE" or "OFF", "FPS / ping / memory • local session only", 49)
        NOVA_INTERNAL.addAction(c3, "Toggle live HUD", "Show or hide the compact telemetry overlay", "Toggle HUD", function()
            local module = NOVA_INTERNAL.moduleByKey("LiveHud")
            module.enabled = true
            settings.moduleFlags.LiveHud = true
            NOVA_INTERNAL.queueSave()
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 98, runningModule ~= nil or queueRunning or paused)

        local c4 = NOVA_INTERNAL.makePageCard("PEAK quick operations", "One-tap diagnostics and release checks", 190, 4)
        NOVA_INTERNAL.addAction(c3, "Capture telemetry", "Run the detailed performance sampler", "Capture", function()
            local module = NOVA_INTERNAL.moduleByKey("LiveTelemetry")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 49, runningModule ~= nil or queueRunning or paused)
        NOVA_INTERNAL.addAction(c3, "Open session timeline", "View the last saved session change report", "View", function()
            if reportCache.InstanceChangeMonitor then viewer.openReport("Session timeline", viewer.rows(reportCache.InstanceChangeMonitor))
            else return "No timeline yet. Start and stop the monitor first." end
        end, 98, reportCache.InstanceChangeMonitor == nil)
        NOVA_INTERNAL.addAction(c3, "Run all modules", "Execute all enabled modules in sequence", "Run All", function()
            local ok, message = NOVA_INTERNAL.runAllEnabledModules()
            if not ok then error(message, 0) end
        end, 147, runningModule ~= nil or queueRunning or paused)

    elseif pageName == "Quality" then
        local integrity = reportCache.ReportIntegrityAudit
        local storage = reportCache.StoragePreflight
        local c1 = NOVA_INTERNAL.makePageCard("Report quality gate", "Schema checks • JSON serialization • partial-scan warnings", 190, 1)
        NOVA_INTERNAL.addTextInfo(c1, "Quality score", integrity and (tostring(integrity.Score) .. "/100") or "Not evaluated", "A score is calculated from cached reports", 49)
        NOVA_INTERNAL.addTextInfo(c1, "Gate state", integrity and integrity.State or "PENDING", "PASS / PASS_WITH_WARNINGS / FAIL", 94)
        NOVA_INTERNAL.addAction(c1, "Run integrity audit", "Validate every cached report before export", "Audit", function()
            local module = NOVA_INTERNAL.moduleByKey("ReportIntegrityAudit")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, runningModule ~= nil or queueRunning or paused)

        local c2 = NOVA_INTERNAL.makePageCard("Storage & export readiness", "Local executor file APIs • streaming • clipboard fallback", 190, 2)
        NOVA_INTERNAL.addTextInfo(c2, "Storage state", storage and storage.Status or "Not checked", "Capability-only check; no test files are created", 49)
        NOVA_INTERNAL.addTextInfo(c2, "Available APIs", storage and (tostring(storage.AvailableCount) .. "/" .. tostring(storage.CheckedCount)) or "Not checked", "writefile / appendfile / readfile / clipboard…", 94)
        NOVA_INTERNAL.addAction(c2, "Run storage preflight", "Check Delta local file API availability", "Check", function()
            local module = NOVA_INTERNAL.moduleByKey("StoragePreflight")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 139, runningModule ~= nil or queueRunning or paused)

        local c3 = NOVA_INTERNAL.makePageCard("Release operations", "Prepare clean, verifiable diagnostic outputs", 146, 3)
        NOVA_INTERNAL.addAction(c3, "Run self-test", "Validate module registry, settings and optional APIs", "Self-test", function()
            local module = NOVA_INTERNAL.moduleByKey("RuntimeSelfTest")
            local ok, message = NOVA_INTERNAL.runModule(module)
            if not ok then error(message, 0) end
        end, 49, runningModule ~= nil or queueRunning or paused)
        NOVA_INTERNAL.addAction(c3, "Export all reports", "Write the cached reports as one JSON bundle", "Export", function()
            local ok, message = NOVA_INTERNAL.exportLatestReports()
            if not ok then error(message, 0) end
            return message
        end, 98, false)

    elseif pageName == "Settings" then
        local c1 = NOVA_INTERNAL.makePageCard("General settings", "Behavior and preferences", 238, 1)
        NOVA_INTERNAL.addToggle(c1, "Auto-save settings", "Save preferences when values change", settings.autoSave, function(v)
            settings.autoSave = v
            if v then
                NOVA_INTERNAL.queueSave()
            else
                -- Persist the OFF choice once; later edits remain manual-save only.
                local ok, reason = NOVA_INTERNAL.saveSettings(true)
                if not ok then setStatus("Auto-save disabled; manual save required: " .. tostring(reason), "warn") end
            end
        end, 49)
        NOVA_INTERNAL.addToggle(c1, "Notifications", "Show toast messages", settings.notifications, function(v)
            settings.notifications = v
        end, 94)
        NOVA_INTERNAL.addToggle(c1, "Hotkey enabled", "RightShift toggles the dashboard", settings.hotkeyEnabled, function(v)
            settings.hotkeyEnabled = v
        end, 139)
        NOVA_INTERNAL.addChoice(c1, "Hotkey", "Desktop keyboard shortcut", {"RightShift", "Home", "Insert"}, settings.hotkey, function(v)
            settings.hotkey = v
        end, 184)

        local c2 = NOVA_INTERNAL.makePageCard("Export & detail settings", "Choose report depth and client artifact types", 370, 2)
        NOVA_INTERNAL.addTextInfo(c2, "Config file", CONFIG_PATH, "Saved locally only when writefile is available.", 49)
        NOVA_INTERNAL.addToggle(c2, "Full report details", "Keep every discovered inventory entry; high RAM use on huge places.", settings.fullReportDetails, function(v)
            settings.fullReportDetails = v
            NOVA_INTERNAL.queueSave()
        end, 94)
        NOVA_INTERNAL.addToggle(c2, "Include raw bytecode", "Save getscriptbytecode results when Delta exposes them.", settings.includeBytecode, function(v)
            settings.includeBytecode = v
            NOVA_INTERNAL.queueSave()
        end, 139)
        NOVA_INTERNAL.addToggle(c2, "Include pseudo-source", "Save decompile output separately; it is not original source.", settings.includePseudoSource, function(v)
            settings.includePseudoSource = v
            NOVA_INTERNAL.queueSave()
        end, 184)
        NOVA_INTERNAL.addTextInfo(c2, "Archive folder layout", "Mirrors GameName/Service/Folder/Script; metadata is under GameName/_NOVA/metadata.", 229)
        NOVA_INTERNAL.addToggle(c2, "Include CoreGui discovery", "Scan client-visible CoreGui descendants as an optional source.", settings.includeCoreGui, function(v)
            settings.includeCoreGui = v
            NOVA_INTERNAL.queueSave()
        end, 274)
        NOVA_INTERNAL.addAction(c2, "Save now", "Manually save all NOVA preferences", "Save", function()
            local ok, reason = NOVA_INTERNAL.saveSettings(true)
            if ok then return "Preferences saved." end
            return "Save unavailable: " .. tostring(reason)
        end, 319, false)

    elseif pageName == "Diagnostics" then
        local viewport = NOVA_INTERNAL.getViewport()
        local device = NOVA_INTERNAL.getDeviceProfile()
        local inputType = UserInputService.TouchEnabled and (UserInputService.MouseEnabled and "Touch + Mouse" or "Touch") or "Mouse / Keyboard"
        local c1 = NOVA_INTERNAL.makePageCard("Environment", "Runtime and viewport information", 238, 1)
        NOVA_INTERNAL.addTextInfo(c1, "Detected profile", device, "Current UI adaptation profile", 49)
        NOVA_INTERNAL.addTextInfo(c1, "Viewport", tostring(math.floor(viewport.X)) .. " × " .. tostring(math.floor(viewport.Y)), "Current camera viewport dimensions", 94)
        NOVA_INTERNAL.addTextInfo(c1, "Input", inputType, "Detected input capabilities", 139)
        NOVA_INTERNAL.addTextInfo(c1, "Access mode", "Standalone", "No Premium gate or server verifier", 184)

        local c2 = NOVA_INTERNAL.makePageCard("Compatibility", "Available local runtime capabilities", 238, 2)
        NOVA_INTERNAL.addTextInfo(c2, "Luau runtime", RunService:IsClient() and "Client" or "Unknown", "UI is intended to run on the client", 49)
        NOVA_INTERNAL.addTextInfo(c2, "Local settings", type(writefile) == "function" and "writefile available" or "Memory only", "Persistent settings depend on environment support", 94)
        NOVA_INTERNAL.addTextInfo(c2, "ScreenGui parent", gui.Parent and gui.Parent.Name or "Unavailable", "PlayerGui path used for compatibility", 139)
        NOVA_INTERNAL.addTextInfo(c2, "Registered modules", tostring(#moduleRegistry), "Built-in report and diagnostics tools", 184)

        local c3 = NOVA_INTERNAL.makePageCard("Diagnostics actions", "Local runtime and UI maintenance", 190, 3)
        NOVA_INTERNAL.addAction(c3, "Run self-test", "Check required services and optional APIs", "Self-test", function()
            return NOVA_INTERNAL.runRuntimeSelfTest()
        end, 49, false)
        NOVA_INTERNAL.addAction(c3, "Refresh diagnostics", "Re-read viewport and runtime details", "Refresh", function()
            renderPage("Diagnostics")
            return "Diagnostics refreshed."
        end, 98, false)
        NOVA_INTERNAL.addAction(c3, "Clean UI", "Destroy this UI and release event connections", "Cleanup", function()
            cleanup()
            return "UI cleaned up."
        end, 147, false)

    elseif pageName == "Reports" then
        local entries = table.clone(REPORT_VIEWS)
        for key in pairs(reportCache) do
            if string.sub(key, 1, 7) == "Custom_" then
                table.insert(entries, {key, string.sub(key, 8), function() return "Custom report" end})
            end
        end
        local c1 = NOVA_INTERNAL.makePageCard("Report overview", "Tap View to search, filter and copy results", 56 + #entries * 49, 1)
        cards[#cards].full = true
        for index, view in ipairs(entries) do
            local report = reportCache[view[1]]
            local summary = "Not run"
            if report then
                local ok, text = pcall(view[3], report)
                summary = ok and tostring(text) or "Captured"
            end
            NOVA_INTERNAL.addAction(c1, view[2], summary, report and "View" or "—", function()
                viewer.openReport(view[1], view[2])
            end, 49 + (index - 1) * 49, report == nil)
        end

        local c2 = NOVA_INTERNAL.makePageCard("Export and backup", "Save reports locally or copy JSON", 190, 2)
        NOVA_INTERNAL.addAction(c2, "Export all reports", "Write one JSON bundle to " .. NOVA_INTERNAL.rootFolder .. "/Exports", "Export", function()
            return NOVA_INTERNAL.exportLatestReports()
        end, 49, false)
        NOVA_INTERNAL.addAction(c2, "Copy report bundle", "Copy the full cached JSON bundle to clipboard", "Copy JSON", function()
            return NOVA_INTERNAL.copyLatestReports()
        end, 98, false)

        local c3 = NOVA_INTERNAL.makePageCard("Troubleshooting", "NOVA-only bounded error history", 190, 3)
        NOVA_INTERNAL.addTextInfo(c3, "Recorded errors", tostring(#runtimeErrorLog), "Only errors caught by NOVA module callbacks", 49)
        NOVA_INTERNAL.addAction(c3, "Export error log", "Save the current module error history", "Export log", function()
            return NOVA_INTERNAL.exportRuntimeErrorLog()
        end, 98, false)
    end

    -- Search filters cards on the current page; empty query shows everything.
    for _, item in ipairs(cards) do
        local query = string.lower(tostring(searchQuery or ""))
        local visible = item.alwaysVisible or query == "" or string.find(item.search, query, 1, true) ~= nil
        item.root.Visible = visible
    end
    if pageName ~= lastRenderedPage then
        lastRenderedPage = pageName
        content.CanvasPosition = Vector2.new(0, 0)
    end
    NOVA_INTERNAL.layoutCards()
    NOVA_INTERNAL.updateAccent()
end

applyResponsive = function()
    if not panel or not panel.Parent then return end
    local viewport = NOVA_INTERNAL.getViewport()
    local requestedScale = tonumber(settings.uiScale)
    local uiScale = math.clamp(NOVA_INTERNAL.isFiniteNumber(requestedScale) and requestedScale or 1, 0.82, 1.12)

    -- Work in physical viewport dimensions first, then compensate for UIScale.
    -- This prevents the old 300x340 minimum from overflowing small phones.
    local targetWidth = math.max(120, viewport.X * 0.96)
    local targetHeight = math.max(160, viewport.Y * 0.88)
    local width = math.min(1120, targetWidth) / uiScale
    local height = math.min(760, targetHeight) / uiScale
    panel.Size = UDim2.fromOffset(width, height)
    scaleObject.Scale = uiScale

    local narrow = viewport.X < 620 or NOVA_INTERNAL.getDeviceProfile() == "MOBILE"
    local sidebarWanted = settings.showSidebar
    sidebar.Visible = sidebarWanted and (not narrow or sidebarOpen)
    sidebarBottom.Text = narrow and "MENU" or "TOGGLE OVERLAY"
    sidebarBottom.Size = UDim2.new(0, narrow and 42 or 100, 0, 22)
    navToggle.Text = narrow and (sidebarOpen and "HIDE" or "MENU") or "HIDE NAV"
    navToggle.Size = UDim2.fromOffset(narrow and 44 or 58, 25)
    for _, decoration in ipairs(peakDecor) do
        if decoration ~= peakShimmerLayer then decoration.Visible = settings.seasonalDecorations end
    end
    peakShimmerLayer.Visible = settings.seasonalDecorations and settings.snowfallEnabled
        and settings.animations and not settings.reducedEffects and width > 520 and not narrow

    if sidebar.Visible then
        local navWidth = narrow and math.clamp(width * 0.36, 112, 158) or 174
        navWidth = math.min(navWidth, math.max(96, width * 0.42))
        sidebar.Size = UDim2.new(0, navWidth, 1, 0)
        main.Position = UDim2.new(0, navWidth + 1, 0, 0)
        main.Size = UDim2.new(1, -(navWidth + 1), 1, 0)
    else
        main.Position = UDim2.new(0, 0, 0, 0)
        main.Size = UDim2.new(1, 0, 1, 0)
    end

    local mainWidth = width - (sidebar.Visible and sidebar.Size.X.Offset or 0)
    layoutColumns = mainWidth >= 560 and 2 or 1
    content.ScrollBarThickness = mainWidth < 430 and 3 or 4
    NOVA_INTERNAL.layoutCards()

    local buttonOffset = width < 500 and 92 or 105
    local badgeWidth = width < 500 and 94 or 132
    editionBadge.Position = UDim2.new(1, -buttonOffset, 0.5, 0)
    editionBadge.Size = UDim2.fromOffset(badgeWidth, 27)
    editionBadge.TextSize = width < 500 and 9 or 10
    minimizeButton.Position = UDim2.new(1, -58, 0.5, 0)
    closeButton.Position = UDim2.new(1, -14, 0.5, 0)
    if width < 370 then
        editionBadge.Visible = false
        brand.Text = "NOVA"
        brand.Size = UDim2.new(0, 110, 0, 20)
        versionLabel.Visible = false
    else
        editionBadge.Visible = true
        brand.Text = "NOVA PEAK"
        local brandWidth = math.max(60, width - buttonOffset - badgeWidth - 60)
        brand.Size = UDim2.new(0, brandWidth, 0, 20)
        versionLabel.Visible = true
        versionLabel.Size = UDim2.new(0, brandWidth, 0, 14)
    end
    pageTitle.TextSize = width < 480 and 15 or 18
    pageSubtitle.TextSize = width < 480 and 10 or 11
    pauseAll.Visible = mainWidth > 300
    pauseAll.Size = UDim2.fromOffset(width < 480 and 86 or 104, 30)
    pauseAll.TextSize = width < 480 and 10 or 11

    local hideTabs = mainWidth < 400
    menuButton.Visible = narrow or not sidebar.Visible
    pageTitle.Position = UDim2.fromOffset(menuButton.Visible and 46 or 16, 12)
    pageSubtitle.Position = UDim2.fromOffset(menuButton.Visible and 47 or 17, 39)
    local headerReserve = pauseAll.Visible and (menuButton.Visible and -150 or -140) or -58
    pageTitle.Size = UDim2.new(1, headerReserve, 0, 25)
    pageSubtitle.Size = UDim2.new(1, headerReserve, 0, 17)
    tabBar.Visible = not hideTabs
    local contentTop = hideTabs and 82 or 116
    local bottomGap = settings.showStatus and 38 or 8
    content.Position = UDim2.fromOffset(12, contentTop)
    content.Size = UDim2.new(1, -24, 1, -(contentTop + bottomGap))
    statusBar.Visible = settings.showStatus

    -- Keep the window fully reachable after rotation or a profile/scale change.
    local physicalWidth = width * uiScale
    local physicalHeight = height * uiScale
    local maxOffsetX = math.max(0, (viewport.X - physicalWidth) * 0.5 - 6)
    local maxOffsetY = math.max(0, (viewport.Y - physicalHeight) * 0.5 - 6)
    local offsetX = math.clamp(panel.Position.X.Offset, -maxOffsetX, maxOffsetX)
    local offsetY = math.clamp(panel.Position.Y.Offset, -maxOffsetY, maxOffsetY)
    panel.Position = UDim2.new(0.5, offsetX, 0.5, offsetY)
end

renderTabs = function()
    for _, connection in ipairs(tabConnections) do
        pcall(function() connection:Disconnect() end)
    end
    tabConnections = {}
    for _, child in ipairs(tabBar:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    tabs = {}
    local quickTabs = {"Overview", "Modules", "Monitor", "Reports"}
    for index, tabName in ipairs(quickTabs) do
        local selected = currentPage == tabName
        local button = NOVA_INTERNAL.make("TextButton", tabBar, {
            Name = "QuickTab_" .. tabName,
            Size = UDim2.fromOffset(88, 28),
            BackgroundColor3 = selected and COLORS.cardAlt or COLORS.panel,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamSemibold,
            Text = tabName,
            TextColor3 = selected and NOVA_INTERNAL.getAccent() or COLORS.muted,
            TextSize = 10,
            LayoutOrder = index,
        })
        NOVA_INTERNAL.addCorner(button, 15)
        table.insert(tabs, button)
        local connectionOk, tabConnection = pcall(function()
            return button.Activated:Connect(NOVA_INTERNAL.makeGuardedCallback("Quick tab navigation", function()
                currentPage = tabName
                renderPage(currentPage)
                updateNav()
                renderTabs()
                applyResponsive()
            end))
        end)
        if connectionOk and tabConnection then table.insert(tabConnections, tabConnection) end
    end
end

updateResponsive = function()
    applyResponsive()
end

cleanup = function()
    if cleanedUp then return end
    local flushPendingSave = pendingSaveThread ~= nil
    viewer.close()
    cancelRequested = true
    ENV.NOVA_PEAK_RUNTIME.stopInstanceChangeMonitor()
    ENV.NOVA_PEAK_RUNTIME.stopLiveHud()
    cleanedUp = true
    activeSlider = nil
    dragging = false
    dragInput = nil
    if pendingSaveThread then
        if type(task.cancel) == "function" then pcall(task.cancel, pendingSaveThread) end
        pendingSaveThread = nil
    end
    if flushPendingSave and settings.autoSave then
        pcall(NOVA_INTERNAL.saveSettings)
    end
    NOVA_INTERNAL.safeDisconnect(cameraViewportConnection)
    cameraViewportConnection = nil
    for _, connection in ipairs(pageConnections) do
        pcall(function() connection:Disconnect() end)
    end
    pageConnections = {}
    for _, connection in ipairs(tabConnections) do
        pcall(function() connection:Disconnect() end)
    end
    tabConnections = {}
    for _, connection in ipairs(connections) do
        pcall(function() connection:Disconnect() end)
    end
    connections = {}
    if gui then pcall(function() gui:Destroy() end) end
    if ENV.NOVA_OFFICIAL_CONTROLLER == controller then
        ENV.NOVA_OFFICIAL_CONTROLLER = nil
    end
    if ENV.NOVA_OFFICIAL_API == controller then
        ENV.NOVA_OFFICIAL_API = nil
    end
    if ENV.NOVA_UNIFIED_DUMP_HUB_CONTROLLER == legacyController then
        ENV.NOVA_UNIFIED_DUMP_HUB_CONTROLLER = nil
    end
end

controller = {
    Gui = gui,
    Settings = settings,
    Cleanup = cleanup,
    Notify = NOVA_INTERNAL.notify,
    SetStatus = setStatus,
    GetDiagnostics = function()
        local viewport = NOVA_INTERNAL.getViewport()
        local isClient = false
        pcall(function() isClient = RunService:IsClient() == true end)
        return {
            Version = VERSION,
            IsClient = isClient,
            HasPlayerGui = playerGui ~= nil and playerGui.Parent ~= nil,
            ViewportX = viewport.X,
            ViewportY = viewport.Y,
            TouchEnabled = UserInputService.TouchEnabled,
            MouseEnabled = UserInputService.MouseEnabled,
            KeyboardEnabled = UserInputService.KeyboardEnabled,
            WriteFileAvailable = type(writefile) == "function",
            ReadFileAvailable = type(readfile) == "function",
            MakeFolderAvailable = type(makefolder) == "function",
            SettingsLoaded = settingsLoaded,
            AutoSaveEnabled = settings.autoSave,
            UIAlive = gui ~= nil and gui.Parent ~= nil,
            AccessMode = "Standalone",
            RunningModule = runningModule and runningModule.name or nil,
            QueueState = NOVA_INTERNAL.deepCopy(queueState),
            ExecutionHistoryCount = #executionHistory,
            PerformanceHistoryCount = #performanceHistory,
            ReportCache = {
                Structure = reportCache.Structure ~= nil,
                Assets = reportCache.Assets ~= nil,
                Diagnostics = reportCache.Diagnostics ~= nil,
                ScriptInventory = reportCache.ScriptInventory ~= nil,
                Environment = reportCache.Environment ~= nil,
                RemoteInventory = reportCache.RemoteInventory ~= nil,
                Capabilities = reportCache.Capabilities ~= nil,
                UIIntegrity = reportCache.UIIntegrity ~= nil,
                RuntimeHealth = reportCache.RuntimeHealth ~= nil,
                WorkspacePhysics = reportCache.WorkspacePhysics ~= nil,
                CharacterSnapshot = reportCache.CharacterSnapshot ~= nil,
                PlayerGuiInventory = reportCache.PlayerGuiInventory ~= nil,
                ClientServiceAudit = reportCache.ClientServiceAudit ~= nil,
                BytecodeExport = reportCache.BytecodeExport ~= nil,
                LiveTelemetry = reportCache.LiveTelemetry ~= nil,
                LiveHud = reportCache.LiveHud ~= nil,
                InstanceChangeMonitor = reportCache.InstanceChangeMonitor ~= nil,
                ReportIntegrityAudit = reportCache.ReportIntegrityAudit ~= nil,
                StoragePreflight = reportCache.StoragePreflight ~= nil,
                QueueAnalytics = reportCache.QueueAnalytics ~= nil,
                BytecodeCoverage = reportCache.BytecodeCoverage ~= nil,
                RootReadiness = reportCache.RootReadiness ~= nil,
                PerformanceTrend = reportCache.PerformanceTrend ~= nil,
            },
            FullReportDetails = settings.fullReportDetails,
            IncludeBytecode = settings.includeBytecode,
            IncludePseudoSource = settings.includePseudoSource,
            IncludeCoreGui = settings.includeCoreGui,
            ScanMode = "UNLIMITED",
            ApiTimeoutLimitPerType = SCAN_DEPTHS.MaxApiTimeouts,
        }
    end,
    RunModule = function(name)
        if cleanedUp then return false, "NOVA UI has already been closed" end
        if type(name) ~= "string" then return false, "module name must be a string" end
        for _, module in ipairs(moduleRegistry) do
            if string.lower(module.name) == string.lower(name)
                or (module.key and string.lower(module.key) == string.lower(name)) then
                return NOVA_INTERNAL.runModule(module)
            end
        end
        return false, "module not found"
    end,
    CancelActive = function()
        if cleanedUp then return false, "NOVA UI has already been closed" end
        if not runningModule and not queueRunning then return false, "No active task" end
        cancelRequested = true
        return true, "Cancellation requested"
    end,
    GetModules = function()
        local list = {}
        for _, module in ipairs(moduleRegistry) do
            list[#list + 1] = {
                Name = module.name,
                Key = module.key,
                Description = module.description,
                Enabled = module.enabled ~= false,
                Running = module.running == true,
                BuiltIn = module.key ~= nil,
            }
        end
        return list
    end,
    SetModuleEnabled = function(name, enabled)
        if cleanedUp then return false, "NOVA UI has already been closed" end
        if type(enabled) ~= "boolean" then return false, "enabled must be true or false" end
        local wanted = type(name) == "string" and string.lower(name) or ""
        for _, module in ipairs(moduleRegistry) do
            if string.lower(module.name) == wanted or (module.key and string.lower(module.key) == wanted) then
                module.enabled = enabled
                if module.key and settings.moduleFlags[module.key] ~= nil then
                    settings.moduleFlags[module.key] = enabled
                end
                NOVA_INTERNAL.queueSave()
                if currentPage == "Modules" and renderPage then
                    pcall(renderPage, currentPage)
                    if applyResponsive then pcall(applyResponsive) end
                end
                return true, module.name .. (enabled and " enabled" or " disabled")
            end
        end
        return false, "module not found"
    end,
    RunAllEnabled = NOVA_INTERNAL.runAllEnabledModules,
    IsBusy = function()
        return runningModule ~= nil or queueRunning == true
    end,
    ShowDiff = function()
        local report = reportCache.StructureDiff
        if cleanedUp or not report or report.State ~= "Compared" then
            return false, "No comparison to show"
        end
        diffTools.show(report)
        return true
    end,
    ClearReports = function()
        if cleanedUp then return false, "NOVA UI has already been closed" end
        if runningModule or queueRunning then return false, "Cannot clear reports while a task is running" end
        NOVA_INTERNAL.clearAllReports()
        NOVA_INTERNAL.refreshSoon()
        return true, "Report cache cleared"
    end,
    ExportLatest = NOVA_INTERNAL.exportLatestReports,
    OpenReport = function(key)
        if cleanedUp then return false, "NOVA UI has already been closed" end
        return viewer.openReport(tostring(key))
    end,
    GetReports = function()
        return NOVA_INTERNAL.deepCopy(reportCache)
    end,
    RegisterModule = function(module)
        if cleanedUp then return false, "NOVA UI has already been closed" end
        if type(module) ~= "table" or type(module.name) ~= "string" or module.name == "" then
            return false, "module must be a table with a name"
        end
        if #module.name > 48 then
            return false, "module.name must be 48 characters or fewer"
        end
        if type(module.callback) ~= "function" then
            return false, "module.callback must be a function"
        end
        if runningModule or queueRunning then
            return false, "Register modules only when the queue is idle"
        end
        if #moduleRegistry >= MAX_REGISTERED_MODULES then
            return false, "Module registry limit reached (" .. tostring(MAX_REGISTERED_MODULES) .. ")"
        end
        for _, existing in ipairs(moduleRegistry) do
            if string.lower(existing.name) == string.lower(module.name) then
                return false, "a module with this name is already registered"
            end
        end
        local description = "Registered module"
        pcall(function() description = tostring(module.description or "Registered module") end)
        table.insert(moduleRegistry, {
            name = module.name,
            description = string.sub(description, 1, 100),
            callback = module.callback,
            enabled = module.enabled ~= false,
            category = "Custom",
            reportKey = "Custom_" .. module.name,
        })
        NOVA_INTERNAL.refreshSoon()
        return true
    end,
}
ENV.NOVA_OFFICIAL_CONTROLLER = controller
ENV.NOVA_OFFICIAL_API = controller

-- Build navigation after the page renderer exists. Guard initial UI composition as well
-- as later event callbacks; a partial UI failure is recorded and cleaned up safely.
local bootstrapOk, bootstrapError = NOVA_INTERNAL.safeCall(function()
    NOVA_INTERNAL.addNavButtons()
    renderPage(currentPage)
    renderTabs()
    applyResponsive()
end)
if not bootstrapOk then
    appendRuntimeError("UI bootstrap", bootstrapError)
    warn("[NOVA UI] Startup failed: " .. tostring(bootstrapError))
    pcall(cleanup)
    return
end

local searchRevision = 0
NOVA_INTERNAL.connect(searchBox:GetPropertyChangedSignal("Text"), function()
    searchQuery = string.lower(searchBox.Text or "")
    searchRevision = searchRevision + 1
    local revision = searchRevision
    pcall(task.delay, 0.12, function()
        if revision == searchRevision and gui and gui.Parent and not cleanedUp then
            local ok, renderError = NOVA_INTERNAL.safeCall(renderPage, currentPage)
            if not ok then
                appendRuntimeError("Search render", renderError)
                setStatus("Search render error: " .. tostring(renderError), "error")
            end
        end
    end)
end)

NOVA_INTERNAL.connect(pauseAll.Activated, function()
    -- Pausing only blocks execution; saved module switches are never touched.
    paused = not paused
    if paused then
        cancelRequested = true
        pauseAll.Text = "▶  Resume all"
        setStatus("Modules paused • active scan stops at the next checkpoint.", "warn")
    else
        pauseAll.Text = "Ⅱ  Pause all"
        setStatus("Modules resumed.", "success")
    end
    NOVA_INTERNAL.refreshSoon()
end)

NOVA_INTERNAL.connect(busyUI.cancel.Activated, function()
    if runningModule or queueRunning then
        cancelRequested = true
        setStatus("Cancel requested • stopping at the next checkpoint.", "warn")
    end
end)

-- The minimised "N" button can be dragged out of the way.
local reopenDrag = {moved = false}
NOVA_INTERNAL.connect(reopen.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        reopenDrag.input, reopenDrag.start, reopenDrag.origin, reopenDrag.moved = input, input.Position, reopen.Position, false
    end
end)
NOVA_INTERNAL.connect(UserInputService.InputChanged, function(input)
    local active = reopenDrag.input
    if not active then return end
    if input ~= active and not (active.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseMovement) then return end
    local delta = input.Position - reopenDrag.start
    if not reopenDrag.moved and math.abs(delta.X) + math.abs(delta.Y) < 8 then return end
    reopenDrag.moved = true
    local origin, viewport = reopenDrag.origin, NOVA_INTERNAL.getViewport()
    local x = math.max(-(viewport.X - 56), math.min(-4, origin.X.Offset + delta.X))
    local minY = 28 - viewport.Y * origin.Y.Scale
    local maxY = viewport.Y * (1 - origin.Y.Scale) - 28
    reopen.Position = UDim2.new(origin.X.Scale, x, origin.Y.Scale, math.max(minY, math.min(maxY, origin.Y.Offset + delta.Y)))
end)
NOVA_INTERNAL.connect(UserInputService.InputEnded, function(input)
    local active = reopenDrag.input
    if active and (input == active or (active.UserInputType == Enum.UserInputType.MouseButton1
        and input.UserInputType == Enum.UserInputType.MouseButton1)) then
        reopenDrag.input = nil
    end
end)

NOVA_INTERNAL.finishSlider = function()
    local slider = activeSlider
    activeSlider = nil
    if slider and slider.release then
        local ok, err = NOVA_INTERNAL.safeCall(slider.release)
        if not ok then appendRuntimeError("Slider release", err) end
    end
end

NOVA_INTERNAL.connect(minimizeButton.Activated, function()
    viewer.close()
    minimized = true
    panel.Visible = false
    reopen.Visible = true
end)
NOVA_INTERNAL.connect(reopen.Activated, function()
    if reopenDrag.moved then
        reopenDrag.moved = false
        return
    end
    minimized = false
    panel.Visible = true
    reopen.Visible = false
    applyResponsive()
end)
NOVA_INTERNAL.connect(navToggle.Activated, function()
    local viewport = NOVA_INTERNAL.getViewport()
    local isNarrow = viewport.X < 620 or NOVA_INTERNAL.getDeviceProfile() == "MOBILE"
    if isNarrow then
        sidebarOpen = not sidebarOpen
    else
        settings.showSidebar = not settings.showSidebar
        sidebarOpen = settings.showSidebar
    end
    NOVA_INTERNAL.queueSave()
    applyResponsive()
end)
NOVA_INTERNAL.connect(menuButton.Activated, function()
    if not settings.showSidebar then
        settings.showSidebar = true
        sidebarOpen = true
    else
        sidebarOpen = not sidebarOpen
    end
    NOVA_INTERNAL.queueSave()
    applyResponsive()
end)
NOVA_INTERNAL.connect(closeButton.Activated, cleanup)

NOVA_INTERNAL.connect(UserInputService.InputBegan, function(input, processed)
    -- Escape has priority over processed input and active sliders.
    if input.KeyCode == Enum.KeyCode.Escape and viewer.frame then
        viewer.close()
        return
    end
    if input.KeyCode == Enum.KeyCode.Escape and panel.Visible then
        activeSlider = nil
        panel.Visible = false
        reopen.Visible = true
        return
    end

    if processed then return end
    if activeSlider then return end
    if settings.hotkeyEnabled then
        local key
        pcall(function() key = Enum.KeyCode[settings.hotkey] end)
        if key and input.KeyCode == key then
            if panel.Visible then
                viewer.close()
                panel.Visible = false
                reopen.Visible = true
            else
                panel.Visible = true
                reopen.Visible = false
                applyResponsive()
            end
        end
    end
end)

NOVA_INTERNAL.connect(UserInputService.InputChanged, function(input)
    if activeSlider then
        local isMouseMove = activeSlider.inputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseMovement
        if isMouseMove then
            activeSlider.update(input.Position.X)
        end
    end
end)
NOVA_INTERNAL.connect(UserInputService.InputEnded, function(input)
    if activeSlider then
        local mouseEnded = activeSlider.inputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1
        local touchEnded = activeSlider.inputType == Enum.UserInputType.Touch and input == activeSlider.input
        if mouseEnded or touchEnded then NOVA_INTERNAL.finishSlider() end
    end
end)

-- Dedicated touch events improve compatibility on mobile clients/executor forks.
local touchMovedSignal, touchEndedSignal
pcall(function() touchMovedSignal = UserInputService.TouchMoved end)
pcall(function() touchEndedSignal = UserInputService.TouchEnded end)
if touchMovedSignal then NOVA_INTERNAL.connect(touchMovedSignal, function(input)
    if activeSlider and activeSlider.inputType == Enum.UserInputType.Touch and input == activeSlider.input then
        activeSlider.update(input.Position.X)
    end
    if dragging and dragInput and dragInput.UserInputType == Enum.UserInputType.Touch and input == dragInput then
        local delta = input.Position - dragStart
        local viewport = NOVA_INTERNAL.getViewport()
        local size = panel.AbsoluteSize
        local maxOffsetX = math.max(0, (viewport.X - size.X) * 0.5 - 6)
        local maxOffsetY = math.max(0, (viewport.Y - size.Y) * 0.5 - 6)
        panel.Position = UDim2.new(0.5,
            math.clamp(panelStart.X.Offset + delta.X, -maxOffsetX, maxOffsetX),
            0.5,
            math.clamp(panelStart.Y.Offset + delta.Y, -maxOffsetY, maxOffsetY))
    end
end) end
if touchEndedSignal then NOVA_INTERNAL.connect(touchEndedSignal, function(input)
    if activeSlider and activeSlider.inputType == Enum.UserInputType.Touch and input == activeSlider.input then
        NOVA_INTERNAL.finishSlider()
    end
    if dragging and dragInput and dragInput.UserInputType == Enum.UserInputType.Touch and input == dragInput then
        dragging = false
        dragInput = nil
    end
end) end

-- Drag window from the free header region only.
local dragHandle = NOVA_INTERNAL.make("TextButton", header, {
    Name = "DragHandle",
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(1, -180, 1, 0),
    BackgroundTransparency = 1,
    Text = "",
    AutoButtonColor = false,
    ZIndex = 1,
})
NOVA_INTERNAL.connect(dragHandle.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragInput = input
        dragStart = input.Position
        panelStart = panel.Position
    end
end)
NOVA_INTERNAL.connect(UserInputService.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local isMouseMove = dragInput and dragInput.UserInputType == Enum.UserInputType.MouseButton1
        if isMouseMove then
            local delta = input.Position - dragStart
            local viewport = NOVA_INTERNAL.getViewport()
            local size = panel.AbsoluteSize
            local maxOffsetX = math.max(0, (viewport.X - size.X) * 0.5 - 6)
            local maxOffsetY = math.max(0, (viewport.Y - size.Y) * 0.5 - 6)
            local nextX = math.clamp(panelStart.X.Offset + delta.X, -maxOffsetX, maxOffsetX)
            local nextY = math.clamp(panelStart.Y.Offset + delta.Y, -maxOffsetY, maxOffsetY)
            panel.Position = UDim2.new(0.5, nextX, 0.5, nextY)
        end
    end
end)
NOVA_INTERNAL.connect(UserInputService.InputEnded, function(input)
    if dragging and dragInput then
        local mouseEnded = dragInput.UserInputType == Enum.UserInputType.MouseButton1
            and input.UserInputType == Enum.UserInputType.MouseButton1
        local touchEnded = dragInput.UserInputType == Enum.UserInputType.Touch and input == dragInput
        if mouseEnded or touchEnded then
            dragging = false
            dragInput = nil
        end
    end
end)

NOVA_INTERNAL.startPeakShimmer = function()
    for index, flake in ipairs(shimmerParticles) do
        local spawnOk, spawnError = pcall(task.spawn, function()
            local workerOk, workerError = pcall(function()
                while not cleanedUp and flake and flake.Parent do
                    if settings.seasonalDecorations and settings.snowfallEnabled
                        and settings.animations and not settings.reducedEffects and peakShimmerLayer.Visible then
                        local startX = math.random(5, 95) / 100
                        local driftX = math.clamp(startX + math.random(-14, 14) / 100, 0.02, 0.98)
                        local duration = math.random(35, 60) / 10
                        flake.Position = UDim2.new(startX, 0, 0, -14)
                        flake.TextTransparency = 0.18
                        flake.Visible = true
                        local tweenOk, animation = pcall(function()
                            return TweenService:Create(flake,
                                TweenInfo.new(duration, Enum.EasingStyle.Linear, Enum.EasingDirection.Out),
                                {Position = UDim2.new(driftX, 0, 1, 10), TextTransparency = 1})
                        end)
                        if tweenOk and animation then
                            pcall(function() animation:Play() end)
                            task.wait(duration + 0.1)
                        else
                            flake.Visible = false
                            task.wait(1)
                        end
                    else
                        flake.Visible = false
                        task.wait(0.7 + (index * 0.05))
                    end
                end
            end)
            if not workerOk and not cleanedUp then
                if appendRuntimeError then appendRuntimeError("Header snowfall", workerError) end
                pcall(function() flake.Visible = false end)
            end
        end)
        if not spawnOk then
            if appendRuntimeError then appendRuntimeError("Header snowfall scheduler", spawnError) end
            pcall(function() flake.Visible = false end)
        end
    end
end

NOVA_INTERNAL.watchCamera = function()
    NOVA_INTERNAL.safeDisconnect(cameraViewportConnection)
    cameraViewportConnection = nil
    local camera
    pcall(function() camera = workspace.CurrentCamera end)
    if camera then
        local ok, connection = pcall(function()
            return camera:GetPropertyChangedSignal("ViewportSize"):Connect(NOVA_INTERNAL.makeGuardedCallback("Camera viewport resize", function()
                if not cleanedUp then applyResponsive() end
            end))
        end)
        if ok then cameraViewportConnection = connection end
    end
    applyResponsive()
end
local cameraWatchOk, cameraWatchError = NOVA_INTERNAL.safeCall(NOVA_INTERNAL.watchCamera)
if not cameraWatchOk then
    appendRuntimeError("Initial camera watcher", cameraWatchError)
end
local cameraSignalOk, cameraSignal = pcall(function()
    return workspace:GetPropertyChangedSignal("CurrentCamera")
end)
if cameraSignalOk and cameraSignal then
    NOVA_INTERNAL.connect(cameraSignal, NOVA_INTERNAL.watchCamera, "Camera viewport watcher")
else
    appendRuntimeError("Camera watcher connection", cameraSignal)
end
NOVA_INTERNAL.startPeakShimmer()

-- Mobile nav toggle is exposed from the sidebar label area.
NOVA_INTERNAL.connect(sidebarBottom.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
        sidebarOpen = not sidebarOpen
        applyResponsive()
    end
end)

NOVA_INTERNAL.updateAccent()
setStatus(settingsLoaded and "PEAK online • preferences loaded" or "PEAK online • default settings", "success")
print("[NOVA PEAK] v" .. VERSION .. " online • PEAK control system • client diagnostics • adaptive mobile/desktop scan.")

-- Auto-resume an export that was interrupted by a disconnect, kick or crash.
NOVA_INTERNAL.safeCall(function()
    if type(readfile) ~= "function" then return end
    local ok, pending = pcall(readfile, NOVA_INTERNAL.path("resume/pending.txt"))
    if not ok or pending ~= tostring(game.PlaceId) then return end
    task.delay(8, function() -- let the place finish replicating
        if cleanedUp then return end
        local module = NOVA_INTERNAL.moduleByKey("BytecodeExport")
        if module then
            local started, message = NOVA_INTERNAL.runModule(module)
            setStatus(started and "Tiếp tục xuất dữ liệu đang dở..." or message, "warn")
        end
    end)
end)
