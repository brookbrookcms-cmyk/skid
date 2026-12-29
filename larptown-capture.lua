-- larptown-capture.lua | Roblox Luau executor | source capture with status
local statusLabel
local function report(message)
    if statusLabel then statusLabel.Text = message end
    warn("[Capture] " .. message)
end
local uiOk, uiErr = pcall(function()
    local player = game:GetService("Players").LocalPlayer
    local parent = player:WaitForChild("PlayerGui", 10)
    assert(parent, "PlayerGui unavailable")
    local previous = parent:FindFirstChild("CaptureStatus")
    if previous then previous:Destroy() end
    local gui = Instance.new("ScreenGui")
    gui.Name = "CaptureStatus"
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 100
    gui.Parent = parent
    local frame = Instance.new("Frame")
    frame.Size = UDim2.fromOffset(310, 150)
    frame.Position = UDim2.new(0.5, -155, 0, 30)
    frame.BackgroundColor3 = Color3.fromRGB(23, 28, 42)
    frame.Parent = gui
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -40, 0, 30)
    title.Position = UDim2.fromOffset(10, 0)
    title.BackgroundTransparency = 1
    title.TextColor3 = Color3.new(1, 1, 1)
    title.Text = "Source capture"
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame
    local close = Instance.new("TextButton")
    close.Size = UDim2.fromOffset(28, 28)
    close.Position = UDim2.new(1, -30, 0, 2)
    close.Text = "×"
    close.Parent = frame
    close.Activated:Connect(function() gui:Destroy() end)
    statusLabel = Instance.new("TextLabel")
    statusLabel.Size = UDim2.new(1, -20, 1, -40)
    statusLabel.Position = UDim2.fromOffset(10, 34)
    statusLabel.BackgroundTransparency = 1
    statusLabel.TextColor3 = Color3.new(1, 1, 1)
    statusLabel.TextWrapped = true
    statusLabel.TextYAlignment = Enum.TextYAlignment.Top
    statusLabel.TextXAlignment = Enum.TextXAlignment.Left
    statusLabel.Text = "Starting…"
    statusLabel.Parent = frame
end)
if not uiOk then warn("[Capture UI] " .. tostring(uiErr)) end
local function run()
-- larptown-capture.lua | Roblox Luau executor | restricted dynamic source capture
-- Runs the outer loader in a limited environment and stops at nested compilation.
local url = "https://api.x8stuff.lol/scripts/loader.lua"
local compile = loadstring
local bind = setfenv
assert(type(compile) == "function" and type(bind) == "function",
    "This harness requires loadstring and setfenv.")
report("Fetching outer loader…")
local source = game:HttpGet(url)
assert(type(source) == "string" and #source > 0, "Empty loader response")

local captures = {}
local requests = {}
local env = {}
local function capture(text, name)
    if type(text) ~= "string" then error("Non-string compilation input", 0) end
    table.insert(captures, {source = text, name = tostring(name or "chunk")})
    return function() error("CAPTURE_STOP", 0) end
end
local proxy = {}
function proxy:HttpGet(address)
    table.insert(requests, tostring(address))
    if address == url then return source end
    error("Network request blocked by capture harness", 0)
end
local allowed = {
    assert = assert, error = error, ipairs = ipairs, pairs = pairs,
    next = next, select = select, tonumber = tonumber, tostring = tostring,
    type = type, typeof = typeof, pcall = pcall, xpcall = xpcall,
    rawequal = rawequal, rawget = rawget, rawset = rawset, rawlen = rawlen,
    getmetatable = getmetatable, setmetatable = setmetatable,
    math = math, string = string, table = table, bit32 = bit32,
    coroutine = coroutine, utf8 = utf8, buffer = buffer, vector = vector,
    unpack = unpack, newproxy = newproxy, gcinfo = gcinfo,
    game = proxy, loadstring = capture
}
for k, v in pairs(allowed) do env[k] = v end
env._G = env
env.getfenv = function() return env end
report("Loader received. Compiling…")
local fn, err = compile(source, "outer-loader")
assert(fn, err)
bind(fn, env)
report("Running outer loader with restricted globals…")
local ok, result = pcall(fn)
report("Loader returned. Captures: " .. #captures .. (ok and "" or "\n" .. tostring(result)))
local function save(name, contents)
    if type(writefile) == "function" then
        local saved, why = pcall(writefile, name, contents)
        if saved then print("Saved " .. name) return end
        warn("Could not save " .. name .. ": " .. tostring(why))
    end
    if type(setclipboard) == "function" then
        local copied = pcall(setclipboard, contents)
        if copied then print("Copied " .. name .. " to clipboard") return end
    end
    print(name .. " captured in memory only")
end
for i, entry in ipairs(captures) do
    save("larptown-capture-" .. i .. ".lua", entry.source)
end
if #captures == 0 then
    warn("No nested source captured. The loader may use embedded bytecode or require unavailable APIs.")
    if not ok then warn(tostring(result)) end
else
    print("Captured " .. #captures .. " compilation input(s). Captured chunks were not executed.")
end
return {captures = captures, requests = requests, completed = ok, result = tostring(result)}

end
task.spawn(function()
    task.wait()
    local ok, result = pcall(run)
    if not ok then
        report("Startup failed: " .. tostring(result))
    elseif result and result.captures then
        if #result.captures == 0 then
            report("No nested source captured. " .. (result.completed and "The code may be embedded in the VM." or tostring(result.result)))
        else
            report("Captured " .. #result.captures .. " chunk(s). Check executor output for save location.")
        end
    end
end)
