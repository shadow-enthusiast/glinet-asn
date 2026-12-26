-- validator.lua URL: does the router's own RPC layer accept this Subscription URL?
-- Runs the real oui/rpc.lua and the rules in /usr/share/gl-validator.d with the requests of the admin panel
-- (Detect, Apply on a new tunnel, Apply on an existing one). A rejected URL is error -32602 in the panel.
package.path = "/usr/lib/lua/?.lua;" .. package.path
local stub = setmetatable({}, {__index=function() return function() return {} end end})
for _, n in ipairs{"uci","oui.db","oui.ubus","oui.utils","cjson"} do
  package.preload[n] = function() return stub end
end
ngx = setmetatable({log=function() end}, {__index=stub})
-- The rules are readable, the methods behind them are not: only the validation runs.
package.preload["oui.fs"] = function()
  return {access=function(p)
    local f = p:find("^/usr/share/gl%-validator%.d/") and io.open(p)
    if f then f:close() end
    return f ~= nil and f ~= false
  end}
end
local call = require("oui.rpc").call
local valid
for i = 1, 60 do
  local name, value = debug.getupvalue(call, i)
  if name == "valid_rpc" then valid = value end
end
assert(valid, "valid_rpc not found in oui/rpc.lua")
local to = {type="domain", manual=false, url=arg[1]}
local bad = 0
for method, args in pairs{check_domain_online={url=arg[1]}, add_tunnel={name="Tunnel 1", to=to}, set_tunnel={tunnel_id=1, to=to}} do
  local rc = valid("vpn-client", method, args)
  print(method, rc)
  if rc ~= 0 then bad = 1 end
end
os.exit(bad)
