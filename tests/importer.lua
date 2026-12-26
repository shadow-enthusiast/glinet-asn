-- Calls the router's own check_domain_online() with stubs for modules that need a live system.
package.path = "/usr/lib/lua/?.lua;" .. package.path
local stub = setmetatable({}, {__index=function() return function() return {} end end, __call=function() return {} end})
for _, n in ipairs{"uci","oui.fs","oui.ubus","oui.rpc","oui.utils","gl.vpn_err_code","gl.validator","gl.reset_network_utils","cjson"} do
  package.preload[n] = function() return stub end
end
ngx = stub
local fs = setmetatable({access=function(p) local f=io.open(p); if f then f:close() return true end return false end}, {__index=stub})
package.preload["oui.fs"] = function() return fs end
local M = dofile("/usr/lib/oui-httpd/rpc/vpn-client")
local r = M.check_domain_online({url=arg[1]})
print("success="..tostring(r.success), "failed="..tostring(r.failed), "total="..tostring(r.total))
os.exit((r.success or 0) > 10 and r.failed == 0 and 0 or 1)
