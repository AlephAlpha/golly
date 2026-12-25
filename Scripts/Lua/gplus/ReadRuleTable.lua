-- This module is loaded if a script calls require "gplus.ReadRuleTable".
-- (It emulates glife's ReadRuleTable.py.)

local g = golly()
local rt = require "gplus.RuleTree"

local m = {}

--------------------------------------------------------------------------------

local function permu2(xs, keyfunc)
    -- return an array with all the different permutations of the given array,
    -- where the input array may have duplicates
    -- e.g. {1,2,1} -> {{1,2,1}, {1,1,2}, {2,1,1}}
    -- (keyfunc must return a string or number that identifies an item's value)
    if #xs < 2 then return {xs} end
    local result = {}
    local seen = {}
    for i, x in ipairs(xs) do
        local key = keyfunc(x)
        if not seen[key] then
            seen[key] = true
            local ts = {}
            for j, y in ipairs(xs) do
                if j ~= i then ts[#ts+1] = y end
            end
            for _, ps in ipairs(permu2(ts, keyfunc)) do
                result[#result+1] = {x, table.unpack(ps)}
            end
        end
    end
    return result
end

--------------------------------------------------------------------------------

-- With some neighborhoods we permute after building each transition, to avoid
-- creating lots of copies of the same rule. The others are permuted explicitly
-- because we haven't worked out how to permute the Margolus neighborhood while
-- allowing for duplicates.
local PermuteLater = {
    vonNeumann = true, Moore = true, hexagonal = true, triangularVonNeumann = true,
    triangularMoore = true, oneDimensional = true,
}

-- the permutations below use indices that start from 0
local MargolusSymmetries = {
    none = {{0,1,2,3,4,5,6,7}},
    reflect_horizontal = {{0,1,2,3,4,5,6,7},{1,0,3,2,5,4,7,6}},
    reflect_vertical = {{0,1,2,3,4,5,6,7},{2,3,0,1,6,7,4,5}},
    rotate4 = {
        {0,1,2,3,4,5,6,7},{2,0,3,1,6,4,7,5},{3,2,1,0,7,6,5,4},{1,3,0,2,5,7,4,6}},
    rotate4reflect = {
        {0,1,2,3,4,5,6,7},{2,0,3,1,6,4,7,5},{3,2,1,0,7,6,5,4},{1,3,0,2,5,7,4,6},
        {1,0,3,2,5,4,7,6},{0,2,1,3,4,6,5,7},{2,3,0,1,6,7,4,5},{3,1,2,0,7,5,6,4}},
    permute = {},   -- (see below)
}
for _, p in ipairs(permu2({0,1,2,3}, function (x) return x end)) do
    local a, b, c, d = table.unpack(p)
    table.insert(MargolusSymmetries.permute, {a,b,c,d,a+4,b+4,c+4,d+4})
end

local SupportedSymmetries = {
    vonNeumann = {
        none = {{0,1,2,3,4,5}},
        rotate4 = {{0,1,2,3,4,5},{0,2,3,4,1,5},{0,3,4,1,2,5},{0,4,1,2,3,5}},
        rotate4reflect = {{0,1,2,3,4,5},{0,2,3,4,1,5},{0,3,4,1,2,5},{0,4,1,2,3,5},
            {0,4,3,2,1,5},{0,3,2,1,4,5},{0,2,1,4,3,5},{0,1,4,3,2,5}},
        reflect_horizontal = {{0,1,2,3,4,5},{0,1,4,3,2,5}},
        permute = {{0,1,2,3,4,5}}, -- (gets done later)
    },
    Moore = {
        none = {{0,1,2,3,4,5,6,7,8,9}},
        rotate4 = {{0,1,2,3,4,5,6,7,8,9},{0,3,4,5,6,7,8,1,2,9},{0,5,6,7,8,1,2,3,4,9},{0,7,8,1,2,3,4,5,6,9}},
        rotate8 = {{0,1,2,3,4,5,6,7,8,9},{0,2,3,4,5,6,7,8,1,9},{0,3,4,5,6,7,8,1,2,9},{0,4,5,6,7,8,1,2,3,9},
            {0,5,6,7,8,1,2,3,4,9},{0,6,7,8,1,2,3,4,5,9},{0,7,8,1,2,3,4,5,6,9},{0,8,1,2,3,4,5,6,7,9}},
        rotate4reflect = {{0,1,2,3,4,5,6,7,8,9},{0,3,4,5,6,7,8,1,2,9},{0,5,6,7,8,1,2,3,4,9},{0,7,8,1,2,3,4,5,6,9},
            {0,1,8,7,6,5,4,3,2,9},{0,7,6,5,4,3,2,1,8,9},{0,5,4,3,2,1,8,7,6,9},{0,3,2,1,8,7,6,5,4,9}},
        rotate8reflect = {{0,1,2,3,4,5,6,7,8,9},{0,2,3,4,5,6,7,8,1,9},{0,3,4,5,6,7,8,1,2,9},{0,4,5,6,7,8,1,2,3,9},
            {0,5,6,7,8,1,2,3,4,9},{0,6,7,8,1,2,3,4,5,9},{0,7,8,1,2,3,4,5,6,9},{0,8,1,2,3,4,5,6,7,9},
            {0,8,7,6,5,4,3,2,1,9},{0,7,6,5,4,3,2,1,8,9},{0,6,5,4,3,2,1,8,7,9},{0,5,4,3,2,1,8,7,6,9},
            {0,4,3,2,1,8,7,6,5,9},{0,3,2,1,8,7,6,5,4,9},{0,2,1,8,7,6,5,4,3,9},{0,1,8,7,6,5,4,3,2,9}},
        reflect_horizontal = {{0,1,2,3,4,5,6,7,8,9},{0,1,8,7,6,5,4,3,2,9}},
        permute = {{0,1,2,3,4,5,6,7,8,9}} -- (gets done later)
    },
    Margolus = MargolusSymmetries,
    square4_figure8v = MargolusSymmetries,
    square4_figure8h = MargolusSymmetries,
    square4_cyclic = MargolusSymmetries,
    triangularVonNeumann = {
        none = {{0,1,2,3,4}},
        rotate = {{0,1,2,3,4},{0,3,1,2,4},{0,2,3,1,4}},
        rotate_reflect = {{0,1,2,3,4},{0,3,1,2,4},{0,2,3,1,4},{0,3,2,1,4},{0,1,3,2,4},{0,2,1,3,4}},
        permute = {{0,1,2,3,4}} -- (gets done later)
    },
    triangularMoore = {
        none = {{0,1,2,3,4,5,6,7,8,9,10,11,12,13}},
        rotate = {{0,1,2,3,4,5,6,7,8,9,10,11,12,13},
            {0,2,3,1,7,8,9,10,11,12,4,5,6,13},
            {0,3,1,2,10,11,12,4,5,6,7,8,9,13}},
        rotate_reflect = {{0,1,2,3,4,5,6,7,8,9,10,11,12,13},
            {0,2,3,1,7,8,9,10,11,12,4,5,6,13},
            {0,3,1,2,10,11,12,4,5,6,7,8,9,13},
            {0,3,2,1,9,8,7,6,5,4,12,11,10,13},
            {0,2,1,3,6,5,4,12,11,10,9,8,7,13},
            {0,1,3,2,12,11,10,9,8,7,6,5,4,13}},
        permute = {{0,1,2,3,4,5,6,7,8,9,10,11,12,13}}, -- (gets done later)
    },
    oneDimensional = {
        none = {{0,1,2,3}},
        reflect = {{0,1,2,3},{0,2,1,3}},
        permute = {{0,1,2,3}}, -- (gets done later)
    },
    hexagonal = {
        none = {{0,1,2,3,4,5,6,7}},
        rotate2 = {{0,1,2,3,4,5,6,7},{0,4,5,6,1,2,3,7}},
        rotate3 = {{0,1,2,3,4,5,6,7},{0,3,4,5,6,1,2,7},{0,5,6,1,2,3,4,7}},
        rotate6 = {{0,1,2,3,4,5,6,7},{0,2,3,4,5,6,1,7},{0,3,4,5,6,1,2,7},
            {0,4,5,6,1,2,3,7},{0,5,6,1,2,3,4,7},{0,6,1,2,3,4,5,7}},
        rotate6reflect = {{0,1,2,3,4,5,6,7},{0,2,3,4,5,6,1,7},{0,3,4,5,6,1,2,7},
            {0,4,5,6,1,2,3,7},{0,5,6,1,2,3,4,7},{0,6,1,2,3,4,5,7},
            {0,6,5,4,3,2,1,7},{0,5,4,3,2,1,6,7},{0,4,3,2,1,6,5,7},
            {0,3,2,1,6,5,4,7},{0,2,1,6,5,4,3,7},{0,1,6,5,4,3,2,7}},
        permute = {{0,1,2,3,4,5,6,7}}, -- (gets done later)
    },
}

--------------------------------------------------------------------------------

local function key(states)
    -- return a string that identifies the given array of states
    return table.concat(states, " ")
end

--------------------------------------------------------------------------------

function m.ReadRuleTable(filename)
    -- Return n_states, neighborhood, transitions
    -- e.g. 2, "vonNeumann", {{{0},{0,1},{0},{0},{1},{1}}}
    -- Transitions are expanded for symmetries and bound variables.
    -- (Note that scripts must not modify any of the arrays in transitions
    -- because they might be shared.)

    local data = rt.readfile(filename)
    if data == nil then g.exit("Failed to open rule table: "..filename) end

    local vars = {}
    local symmetry_string = ""
    local symmetry = {}
    local n_states = 0
    local neighborhood = ""
    local transitions = {}
    local numparams = 0
    local seen = {}             -- for detecting duplicate transitions

    local function add_transition(t)
        local keys = {}
        for i, states in ipairs(t) do keys[i] = key(states) end
        local k = table.concat(keys, ",")
        if not seen[k] then
            seen[k] = true
            transitions[#transitions+1] = t
        end
    end

    local function bad_line(msg, line)
        g.warn(msg..": "..line)
        g.exit()
    end

    local function parse_state(s, line)
        local state = math.tointeger(tonumber(s))
        if state == nil then bad_line("Unknown state or variable ("..s..") on line", line) end
        return state
    end

    for line in rt.lines(data) do
        if line:find("^#") or line:find("^%s*$") then
            -- ignore comment or blank line
        elseif line:find("^n_states:") then
            n_states = math.tointeger(tonumber(line:sub(10)))
            if n_states == nil or n_states < 0 or n_states > 256 then
                bad_line("n_states out of range", line:sub(10))
            end
        elseif line:find("^neighborhood:") then
            neighborhood = line:sub(14):match("^%s*(.-)%s*$")
            if not SupportedSymmetries[neighborhood] then
                bad_line("Unknown neighborhood", neighborhood)
            end
            numparams = #SupportedSymmetries[neighborhood].none[1]
        elseif line:find("^symmetries:") then
            symmetry_string = line:sub(12):match("^%s*(.-)%s*$")
            if not SupportedSymmetries[neighborhood] then
                bad_line("neighborhood must be specified before symmetries", symmetry_string)
            end
            symmetry = SupportedSymmetries[neighborhood][symmetry_string]
            if not symmetry then
                bad_line("Unknown symmetry", symmetry_string)
            end
        elseif line:find("^var ") then
            -- strip var keyword and any trailing comment
            local s = line:sub(5):gsub("#.*", "")
            -- read each variable into a table mapping string to array of ints
            local states = nil
            for e in s:gmatch("[^%s={},:]+") do
                if states == nil then
                    states = {}         -- e is the new variable's name
                    vars[e] = states
                elseif vars[e] then     -- vars allowed in later vars
                    table.move(vars[e], 1, #vars[e], #states+1, states)
                else
                    states[#states+1] = parse_state(e, line)
                end
            end
        else
            -- assume line is a transition
            local s = line:gsub("#.*", "")      -- strip any trailing comment
            local entries = {}
            if s:find(",") then
                for e in s:gmatch("[^%s,:]+") do entries[#entries+1] = e end
            else
                -- special no-comma format
                for e in s:match("^%s*(.-)%s*$"):gmatch(".") do entries[#entries+1] = e end
            end
            if #entries ~= numparams then
                bad_line("Wrong number of entries (expected "..numparams..") on line", line)
            end
            -- find the variables that repeat within the transition, these are 'bound'
            local count = {}
            local bound_vars = {}
            local var_val_indices = {}
            for _, e in ipairs(entries) do
                count[e] = (count[e] or 0) + 1
                if count[e] == 2 and vars[e] then
                    bound_vars[#bound_vars+1] = e
                    var_val_indices[e] = 1
                end
            end
            -- iterate through all the possible values of each bound variable
            while true do
                local transition = {}
                for i, e in ipairs(entries) do
                    if var_val_indices[e] then
                        transition[i] = { vars[e][var_val_indices[e]] }
                    elseif vars[e] then
                        transition[i] = vars[e]
                    else
                        transition[i] = { parse_state(e, line) }
                    end
                end
                if symmetry_string == "permute" and PermuteLater[neighborhood] then
                    -- permute all but C,C' (first and last entries)
                    local section = table.move(transition, 2, numparams-1, 1, {})
                    for _, permuted_section in ipairs(permu2(section, key)) do
                        local t = { transition[1] }
                        table.move(permuted_section, 1, #permuted_section, 2, t)
                        t[numparams] = transition[numparams]
                        add_transition(t)
                    end
                else
                    -- expand for symmetry using the explicit list
                    for _, sym in ipairs(symmetry) do
                        local t = {}
                        for i, j in ipairs(sym) do t[i] = transition[j+1] end
                        add_transition(t)
                    end
                end
                -- increment the variable values (or break out if done)
                local var_val_to_change = 1
                while var_val_to_change <= #bound_vars do
                    local var_label = bound_vars[var_val_to_change]
                    if var_val_indices[var_label] < #vars[var_label] then
                        var_val_indices[var_label] = var_val_indices[var_label] + 1
                        break
                    else
                        var_val_indices[var_label] = 1
                        var_val_to_change = var_val_to_change + 1
                    end
                end
                if var_val_to_change > #bound_vars then break end
            end
        end
    end

    return n_states, neighborhood, transitions
end

--------------------------------------------------------------------------------

return m
