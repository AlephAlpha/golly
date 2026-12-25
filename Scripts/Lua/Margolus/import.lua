-- Change the selected area from N states to emulated-Margolus states:
-- s -> 1+2s (if in the top-left of the partition)
-- s -> 2+2s (if not)

local g = golly()
local gp = require "gplus"

local r = gp.rect( g.getselrect() )
if r.empty then g.exit("There is no selection.") end

for row = r.top, r.bottom do
    for col = r.left, r.right do
        if col%2 == 1 and row%2 == 1 then
            g.setcell(col, row, 1 + g.getcell(col,row)*2)
        else
            g.setcell(col, row, 2 + g.getcell(col,row)*2)
        end
    end
end
