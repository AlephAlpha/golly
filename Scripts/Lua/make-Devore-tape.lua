-- =================================================
-- A Golly script to write the program and data
-- tapes for the Devore UCC. Load Devore-body.rle
-- and run this script, then set the machine running.
--
-- Tape length: 105k
-- Rep period: 1.02 x 10^11 (102 billion) timesteps
--
-- Script license: public domain
--
-- Contact: tim.hutton@gmail.com
-- Thanks to Ron Hightower and John Devore
--
-- (Lua version of make-Devore-tape.py)
-- =================================================

local g = golly()

local program_tape_x = 322
local program_tape_y = 233
local data_tape_x = 330
local data_tape_y = 8

--[[
Devore instruction set: (the program tape)
0000 goto (following bits give destination)
0001 move data head (D) left
0010 move data head right
0011 jump_if_one [from whichever path is open] (following bits give destination)
0100 m (mark_if_zero) [affects whichever path is open]
0101 e (erase_if_one) [affects whichever path is open]
0110 switch between construction path and data path [D open by default]
0111 x (extend) [all these below only affect C]
1000 xl
1001 xr
1010 r (retract)
1011 rl
1100 rr
1101 i (inject sheath) # legacy from Codd, don't use this! (see below)
1110 j (inject trigger)
1111 stop

Destination bits: first is sign (0=backwards, 1=forwards), followed by
unary count of marks and zero terminator. E.g. 111110=+4, 011110=-4

Marks lie 6 cells below the program tape, and appear on the column before
the start of the command they mark. Not every command needs a mark, just
those jumped-to.

Destination says how many marks forward or backwards to jump. Exception is
when a goto is immediately followed by a mark - in this case the goto
destination is decremented because the next mark is skipped over anyway.

For injection, use the pattern:

         1  1
            1  1  1  1  1
         1  1

Approach from the left into the receiver, then retract. This injects the
sheathing signal. Then call the inject_trigger command. You can then safely
retract away. The inject_sheath command was used by Codd but is now
redundant, it appears.
--]]

local goto_label      = "0000"   -- "goto" is a reserved word in Lua
local toggle_C_or_D   = "0110"
local data_head_left  = "0001"
local data_head_right = "0010"
local extend          = "0111"
local extend_left     = "1000"
local extend_right    = "1001"
local retract         = "1010"
local retract_left    = "1011"
local retract_right   = "1100"
local mark            = "0100"
local erase           = "0101"
local jump_if_one     = "0011"
local inject_sheath   = "1101"   -- not used (see above)
local inject_trigger  = "1110"
local stop            = "1111"

--------------------------------------------------------------------------------

local function write_string(s)
    for i = 1, #s do
        if s:sub(i,i) == "1" then
            g.setcell(program_tape_x, program_tape_y, 1)
        end
        program_tape_x = program_tape_x + 1
    end
end

--------------------------------------------------------------------------------

local function write_data_string(s)
    for i = 1, #s do
        if s:sub(i,i) == "1" then
            g.setcell(data_tape_x, data_tape_y, 1)
        end
        data_tape_x = data_tape_x + 1
    end
end

--------------------------------------------------------------------------------

local function is_label(command)
    return type(command) == "string" and command:sub(-1) == ":"
end

--------------------------------------------------------------------------------

local function write_program(program)
    -- find all the labels
    local label_index = {}
    local num_labels = 0
    for _, command in ipairs(program) do
        if is_label(command) then
            num_labels = num_labels + 1
            label_index[command:sub(1,-2)] = num_labels
        end
    end

    local labels_passed = 0
    for i, command in ipairs(program) do
        if type(command) == "table" then
            -- a repeated command
            write_string(command[1]:rep(command[2]))
        elseif is_label(command) then
            -- a label, make a mark on the marker tape
            g.setcell(program_tape_x-1, program_tape_y-6, 1)
            labels_passed = labels_passed + 1
        elseif command:find(":") then
            -- "goto:label" or "jump_if_one:label"
            local name, label = command:match("^(.-):(.+)$")
            write_string(name == "goto" and goto_label or jump_if_one)
            local jump = label_index[label] - labels_passed
            if jump < 1 then
                jump = jump - 1
            end
            if jump > 1 and is_label(program[i+1]) then
                jump = jump - 1
                -- (if next command is a label we don't need to jump so far)
            end
            write_string(jump < 0 and "0" or "1")
            write_string(("1"):rep(math.abs(jump)).."0")
        else
            -- a normal command
            write_string(command)
        end
    end
end

--------------------------------------------------------------------------------

-- create the program:
-- ("foo:" is a label and {command, n} means repeat the command n times)

local program = {
    -- ---------- data tape copying phase: ------------------------
    "goto:extendup",
    "write1:",
    -- == 1 ==
    extend_right, toggle_C_or_D, mark, toggle_C_or_D, retract_right, extend,
    "nextread:",
    data_head_left,
    "jump_if_one:write1",
    -- 0:
    extend,
    data_head_left,
    "jump_if_one:write1",
    -- == 00 ==
    extend,
    data_head_left,
    "jump_if_one:write1",
    -- == 000 ==
    -- end of copy --
    data_head_right, -- we overshot (first data entry is 01)
    toggle_C_or_D, -- open C
    "retractcopy:",
    retract, extend_left, extend, "jump_if_one:retractdown",
    retract, retract_left, "goto:retractcopy",
    -- ---------- construction phase: ------------------------
    "rowstart:",
    -- move into writing position
    extend_right, extend, extend, extend,
    -- (make a mark at the start of the row for retraction)
    extend_left, extend, toggle_C_or_D, mark, toggle_C_or_D, retract, retract_left,
    "nextcolumn:",
    data_head_right,
    "jump_if_one:1",
    -- 0:
    data_head_right,
    "jump_if_one:01",
    -- == 00 ==
    data_head_right,
    "jump_if_one:001",
    -- == 000 ==
    -- (assume came immediately after start of a new row)
    extend_left, extend, toggle_C_or_D, erase, retract, retract_left,
    retract, retract, retract, retract_right,
    "retractcolumn:",
    extend_left, extend, "jump_if_one:doneretractcolumn",
    retract, retract_left, retract, "goto:retractcolumn",
    "doneretractcolumn:", erase, retract, retract_left,
    "goto:inject",
    "001:",
    -- == 001 ==
    -- retract row --
    toggle_C_or_D, -- open C
    "retractrow:",
    retract, extend_left, extend, "jump_if_one:doneretractrow",
    retract, retract_left, "goto:retractrow",
    "doneretractrow:",
    erase, retract, retract_left, toggle_C_or_D, retract, retract, retract, retract_right,
    extend,
    "goto:rowstart",
    "01:",
    -- == 01 ==
    -- write N 0's --
    extend, extend, extend,
    "goto:nextcolumn",
    "1:",
    data_head_right,
    "jump_if_one:11",
    -- == 10 ==
    -- write a 0 --
    extend,
    "goto:nextcolumn",
    "11:",
    -- == 11 ==
    -- write a 1 --
    extend_right,
    toggle_C_or_D, -- open C
    mark,
    toggle_C_or_D, -- close C
    retract_right,
    extend,
    "goto:nextcolumn",
    -- ------------------------ subroutines (here for speed): -----------------
    "extendup:",
    -- move the construction arm into the starting position
    extend_right,
    {extend, 8},
    -- move up to the right height
    {extend, 234},
    -- move into writing position
    extend_right, extend, extend, extend,
    -- (make a mark at the start of the copy for retraction)
    extend_left, extend, toggle_C_or_D, mark, toggle_C_or_D, retract, retract_left,
    "goto:nextread",
    "retractdown:",
    erase, retract, retract_left, toggle_C_or_D, retract, retract, retract, retract_right,
    {retract, 234},
    extend_left,
    {extend, 366},
    extend_right,
    {extend, 8},
    -- (make a mark at the bottom-left for final retraction)
    extend_left, extend, toggle_C_or_D, mark, toggle_C_or_D, retract, retract_left,
    "goto:rowstart",
    -- end of construction: retract and inject sheath+trigger --
    "inject:",
    retract, extend_right,
    {extend, 89},
    retract, inject_trigger,
    retract, retract, retract,
    stop,
}

--------------------------------------------------------------------------------

-- now write the tapes:

-- Our data tape contains coded construction instructions:
-- 11  : write a 1
-- 10  : write a 0
-- 01  : write n 0's (where n is the value below)
-- 001 : end of row
-- 000 : end of construction
--
-- Each row is scanned from the left edge to the last 1. (A temporary marker
-- is used at the beginning for retraction, so rows can be any length.) Because
-- each row ends with a 1, we know that the sequence 000 cannot appear on the
-- data tape until the very end. This allows us to detect (reading backwards)
-- the 000 sequence, in order to know when to stop copying.
--
-- For retracting vertically after construction another temporary marker is used.
--
-- Following Ron Hightower's work (thanks Ron!) we copy the data tape first and
-- then read it from the far end. The data read head is made slightly prominent
-- to allow the 000 to be skipped (else it would be detected during tape-copy and
-- would cause it to end), but read correctly from the blank space at the end of
-- the data tape nearest the machine.
--
-- The instruction set above was just one that I tried. I'm quite sure it is
-- possible to do this more efficiently.

local n = 3 -- found through experiment to give the shortest data tape
-- must match the "write N 0's" section of the program above
-- (I would have expected 10 or so to be better but anyway.)

-- first we write the program and marker tapes
-- then we encode the whole pattern onto the data tape
-- (program length is mostly unrelated to machine size, so it all works)
write_program(program)

-- write the data tape
local data_tape = {}
local x, y, width, height = table.unpack(g.getrect())   -- copy everything within the bounding rectangle
for row = y+height-1, y, -1 do
    local far_right = x+width-1
    while g.getcell(far_right, row) == 0 do
        far_right = far_right - 1
        if far_right < x then
            g.exit("Empty rows forbidden: "..row)
        end
    end
    local col = x
    while col <= far_right do
        if g.getcell(col, row) == 1 then
            data_tape[#data_tape+1] = "11"      -- write 1
            col = col + 1
        elseif #g.getcells( {col, row, n, 1} ) == 0 then  -- next N cells zero?
            data_tape[#data_tape+1] = "01"
            col = col + n
        else
            data_tape[#data_tape+1] = "10"      -- write 0
            col = col + 1
        end
    end
    data_tape[#data_tape+1] = "001"             -- end of row
end
-- data_tape[#data_tape+1] = "000" -- end of construction (actually we skip this command)
data_tape = table.concat(data_tape)
write_data_string(data_tape:reverse())
-- g.warn(tostring(#data_tape)) -- tell the user how long the tape was

-- activate the injection receiver
for i = 50, 64 do
    g.setcell(i, 230, 2)
    g.setcell(i, 231, 1)
    g.setcell(i, 232, 2)
end
g.setcell(64, 231, 0)
g.setcell(65, 231, 6)
g.setcell(51, 231, 0)
g.setcell(52, 231, 7)
