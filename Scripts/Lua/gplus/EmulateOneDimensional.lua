-- This module is loaded if a script calls require "gplus.EmulateOneDimensional".
-- (It emulates glife's EmulateOneDimensional.py.)

local g = golly()
local rt = require "gplus.RuleTree"

local m = {}

--------------------------------------------------------------------------------

function m.EmulateOneDimensional(neighborhood, n_states, transitions, input_filename)
    -- Emulate a oneDimensional neighborhood rule table with a vonNeumann neighborhood rule tree.
    local _, rule_name = rt.splitpath(input_filename)
    local tree = rt.RuleTree(n_states, 4)
    local all = rt.range(n_states)
    for _, t in ipairs(transitions) do
        -- t is C,W,E,C'
        tree.add_rule({t[1],all,t[3],t[2],all}, t[4][1])    -- C,S,E,W,N,C'
    end
    tree.write(g.getdir("rules")..rule_name..".tree")
    -- use rule_name.tree to create rule_name.rule (no icon info)
    rt.ConvertTreeToRule(rule_name, n_states, {})
    return rule_name
end

--------------------------------------------------------------------------------

return m
