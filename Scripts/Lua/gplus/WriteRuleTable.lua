-- This module is loaded if a script calls require "gplus.WriteRuleTable".
-- (It emulates glife's WriteRuleTable.py.)

local rt = require "gplus.RuleTree"

local m = {}

--------------------------------------------------------------------------------

local function toName(i)
    -- convert 0,1,2,...,26,... to "a","b","c",...,"aa",...
    local output = string.char(97 + i%26)
    if i < 26 then return output end
    return toName(i//26 - 1)..output
end

--------------------------------------------------------------------------------

function m.WriteRuleTable(neighborhood, n_states, transitions, output_filename)
    -- Write a rule table format file for the given rule.
    local out = {}
    out[#out+1] = "neighborhood:"..neighborhood
    out[#out+1] = "symmetries:none"     -- our transitions list is expanded for symmetries
    out[#out+1] = "n_states:"..n_states
    out[#out+1] = ""

    local vars = {}         -- e.g. vars["0,1,2"] = {"aa","bf"} (need multiple names to avoid binding)
    local iNextName = 0
    local tlines = {}       -- the transitions

    -- collect and output the variables
    for _, t in ipairs(transitions) do
        local strings = {}  -- inputs are replaced with strings
        local used = {}     -- variables used in this transition
        for i, inputs in ipairs(t) do
            local s = table.concat(inputs, ",")
            if #inputs ~= 1 then
                -- do we need to make a new variable for this input?
                local var_name = nil
                vars[s] = vars[s] or {}
                for _, name in ipairs(vars[s]) do
                    if not used[name] then
                        -- can use an existing variable
                        var_name = name
                        break
                    end
                end
                if var_name == nil then
                    -- must make a new variable
                    var_name = toName(iNextName)
                    iNextName = iNextName + 1
                    table.insert(vars[s], var_name)
                    out[#out+1] = "var "..var_name.."={"..s.."}"
                end
                used[var_name] = true
                s = var_name
            end
            strings[i] = s
        end
        tlines[#tlines+1] = table.concat(strings, ",")
    end

    -- output the transitions
    out[#out+1] = ""
    out[#out+1] = table.concat(tlines, "\n")

    rt.writefile(output_filename, table.concat(out, "\n").."\n")
end

--------------------------------------------------------------------------------

return m
