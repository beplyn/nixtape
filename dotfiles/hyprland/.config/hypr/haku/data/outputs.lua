-- monitors from outputs/<hostname>.lua; elsewhere none, and session.lua's catch-all
-- rule uses each monitor's preferred mode
local f = io.open("/proc/sys/kernel/hostname")
local host = f and f:read("l") or ""
if f then f:close() end

local ok, outputs = pcall(require, "haku.data.outputs." .. host)
if ok then
    return outputs
end
return { monitors = {} }
