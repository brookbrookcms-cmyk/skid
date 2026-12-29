-- larptown-capture.lua | Roblox Luau executor | restricted dynamic source capture
-- Runs the outer loader in a limited environment and stops at nested compilation.
local url = "https://api.x8stuff.lol/scripts/loader.lua"
local compile = loadstring
local bind = setfenv
assert(type(compile) == "function" and type(bind) == "function",
    "This harness requires loadstring and setfenv.")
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
local fn, err = compile(source, "outer-loader")
assert(fn, err)
bind(fn, env)
local ok, result = pcall(fn)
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
