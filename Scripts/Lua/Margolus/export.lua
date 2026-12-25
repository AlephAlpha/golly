-- Change the entire pattern from emulated-Margolus states to N-state:

local g = golly()
local gp = require "gplus"

local r = gp.rect( g.getrect() )
if r.empty then g.exit("There is no pattern.") end

for row = r.top, r.bottom do
    for col = r.left, r.right do
        local s = g.getcell(col, row)
        -- (skip state 0 because it isn't an emulated-Margolus state)
        if s > 0 then
            g.setcell(col, row, (s + s%2)//2 - 1)
        end
    end
end
