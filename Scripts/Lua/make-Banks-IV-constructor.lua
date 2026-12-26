-- Make a pattern from states 3 and 0, select it and then
-- run this script to make a Banks-IV CA pattern that will then
-- construct the pattern.
--
-- The machine will attempt to activate the pattern by injecting
-- a signal at a special trigger point.
-- See: Patterns/Self-Rep/Banks/Banks-IV-constructor.rle.gz
--
-- You may need to change trigger_row for your pattern, or disable
-- triggering.
--
-- Tim Hutton <tim.hutton@gmail.com>
-- (Lua version of make-Banks-IV-constructor.py)

local g = golly()
local gp = require "gplus"

local r = gp.rect(g.getselrect())
if r.empty then g.exit("There is no selection.") end

local oldsecs = os.clock()

-- we first write the commands to 2 arrays of strings, and then to the grid
local top_tape = {"00"}
local bottom_tape = {"00"}

--------------------------------------------------------------------------------

local function add(tape, s)
    tape[#tape+1] = s
end

--------------------------------------------------------------------------------

local function write_cell(x, y)
    -- write a state 3 to the required position, relative to the centre of the face
    local delay = ("00"):rep(math.abs(y))
    -- delay one of the tapes, to select the correct row
    if     y < 0 then add(top_tape, delay)
    elseif y > 0 then add(bottom_tape, delay)
    end
    -- send out a write arm to the right length
    local arm_length = 2
    while arm_length < x do
        local s = "120"..("00"):rep(arm_length).."12000"
        add(top_tape, s)
        add(bottom_tape, s)
        arm_length = arm_length + 1
    end
    -- send an erasing wing down the arm, to write a cell at the end
    local wing = "120"..("00"):rep(arm_length-3).."120000"
    add(top_tape, wing)
    add(bottom_tape, wing)
    -- undo the delay on the tapes (could just add the difference but this is simpler)
    if     y < 0 then add(bottom_tape, delay)
    elseif y > 0 then add(top_tape, delay)
    end
end

--------------------------------------------------------------------------------

local H_OFFSET = 10     -- how far from the construction face should the new pattern be?

local half_height = r.height // 2

-- write the cells that are in state 3 (can ignore the zeros)
-- (still plenty of room for optimisation here)
for col = r.right, r.left, -1 do
    -- if large selection then give some indication of progress
    local newsecs = os.clock()
    if newsecs - oldsecs >= 1.0 then
        oldsecs = newsecs
        g.update()
    end
    for row = r.top, r.bottom do
        if g.getcell(col, row) == 3 then
            write_cell(H_OFFSET + col - r.left, row - r.top - half_height)
        end
    end
end

-- trigger
local trigger_row = 3   -- from the vertical middle
write_cell(H_OFFSET + 2, trigger_row)

-- (optional) restore the trigger input
write_cell(H_OFFSET - 3, trigger_row - 1)
write_cell(H_OFFSET - 2, trigger_row + 2)
write_cell(H_OFFSET - 2, trigger_row + 1)   -- actually just sends an erasing wing
write_cell(H_OFFSET, trigger_row - 2)
write_cell(H_OFFSET, trigger_row + 2)

local fx = r.left - 20              -- constructing face
local fy = r.top + r.height * 2     -- centre of constructing face
half_height = half_height + 10

-- draw the constructing face
for cy = fy - (half_height - 6), fy + (half_height - 6) do
    g.setcell(fx, cy, 3)
end

-- these are the x,y offsets of the cells in the top shoulder
-- (the bottom shoulder is a mirror image)
local shoulder = {
    { 0, 0}, { 0,-3}, {-1,-3}, { 1,-3}, {-1,-2}, { 1,-2}, { 1,-1},
    { 1, 1}, { 1, 2}, { 1, 3}, { 1, 4}, { 1, 5},
    {-1, 2}, {-1, 3}, {-1, 4}, {-1, 5},
    { 2,-1}, { 3,-1}, { 3, 0}, { 2, 1}, { 3, 1}, { 2, 4}, {-2, 5}
}
for _, cell in ipairs(shoulder) do
    local dx, dy = cell[1], cell[2]
    g.setcell(fx + dx, fy - half_height + dy, 3)
    g.setcell(fx + dx, fy + half_height - dy, 3)
end

--------------------------------------------------------------------------------

local function draw_tape(tape, y)
    local x = fx - 1
    for state in table.concat(tape):gmatch("%d") do
        g.setcell(x, y - 1, 3)
        g.setcell(x, y, tonumber(state))
        g.setcell(x, y + 1, 3)
        x = x - 1
    end
end

--------------------------------------------------------------------------------

draw_tape(top_tape, fy - half_height)
draw_tape(bottom_tape, fy + half_height)
