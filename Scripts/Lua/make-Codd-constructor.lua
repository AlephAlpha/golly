-- Make a pattern from states 1 and 0, select it and then
-- run this script to make a Codd CA pattern that will then
-- construct the pattern. The constructor will then attempt
-- to inject sheathing and triggering signals to a point one
-- up from the pattern's bottom-left corner.
--
-- See example: Patterns/Self-Rep/Codd/golly-constructor.rle.gz
--
-- Tim Hutton <tim.hutton@gmail.com>
-- (Lua version of make-Codd-constructor.py)

local g = golly()
local gp = require "gplus"

local r = gp.rect(g.getselrect())
if r.empty then g.exit("There is no selection.") end

local oldsecs = os.clock()

-- these are the commands:
local extend         = "70116011"
local extend_left    = "4011401150116011"
local extend_right   = "5011501140116011"
local retract        = "4011501160116011"
local retract_left   = "5011601160116011"
local retract_right  = "4011601160116011"
local mark           = "701160114011501170116011"
local erase          = "601170114011501160116011"   -- not used
local sense          = "70117011"                   -- not used
local cap            = "40116011"                   -- not used
local inject_sheath  = "701150116011"
local inject_trigger = "60117011701160116011"
-- (sometimes you don't need two blanks after each command but I haven't analysed this fully)

-- we first write the commands to an array of strings, and then to the grid
-- (we start off facing right, at the bottom-left of the construction area)
local tape = {"11"}

--------------------------------------------------------------------------------

local function add(command, count)
    tape[#tape+1] = command:rep(count or 1)
end

--------------------------------------------------------------------------------

-- write the cells that are in state 1 (can ignore the zeros)
-- (still plenty of room for optimisation here)
for row = r.top, r.bottom do
    -- if large selection then give some indication of progress
    local newsecs = os.clock()
    if newsecs - oldsecs >= 1.0 then
        oldsecs = newsecs
        g.update()
    end
    for col = r.left, r.right do
        local state = g.getcell(col, row)
        if state == 1 then
            local across = 4 + col - r.left
            local up = r.top + r.height - row
            add(extend, across)
            add(extend_left)
            add(extend, up)
            add(mark)
            add(retract, up)
            add(retract_left)
            add(retract, across)
        elseif state ~= 0 then
            g.exit("Cells in the selected area must be in states 0 or 1 only.")
        end
    end
end

-- finally we sheath and trigger and retract
add(extend_left)
add(extend, 4)
add(extend_right)
add(extend)
add(inject_sheath)
add("1", 50)
add(inject_trigger)
add(retract, 2)
add(retract_right)
add(retract, 4)
add(retract_left)

-- now write the tape out
local x = r.left + r.width + 10
local y = r.top + r.height + 10
g.setcell(x + 1, y, 2)
for state in table.concat(tape):gmatch("%d") do
    g.setcell(x, y - 1, 2)
    g.setcell(x, y, tonumber(state))
    g.setcell(x, y + 1, 2)
    x = x - 1
end
