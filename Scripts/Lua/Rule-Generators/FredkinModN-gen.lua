-- Generator for Fredkin-mod-n rules.
-- Based on FredkinModN-gen.py.

local g = golly()
local rt = require "gplus.RuleTree"
local EmulateHexagonal = require "gplus.EmulateHexagonal".EmulateHexagonal
local EmulateTriangular = require "gplus.EmulateTriangular".EmulateTriangular

local spec = g.getstring(
[[
This script will write and select the rule "Fredkin-mod-n", for a given N.

This rule is the Winograd extension of the Fredkin Replicator rule (the parity rule):
  c,{s} -> sum(s)%N    (where N=2 for the original parity rule)

If N is prime, this will result in any pattern being replicated at N^m timesteps
(if the pattern is small enough that it doesn't overlap its copies).

Specify the neighborhood (N = von Neumann, M = Moore, T = triangular von Neumann,
H = hexagonal, TM = triangular Moore) and the value of N (2-255). e.g. H2, N7

(Larger values of N can take a long time.)
]], "N3", "Enter specification:")

-- for each neighborhood we need the number of neighbors and a converter
local nhoods = {
    N =  {"vonNeumann", 4, rt.ConvertRuleTableTransitionsToRuleTree},
    M =  {"Moore", 8, rt.ConvertRuleTableTransitionsToRuleTree},
    T =  {"triangularVonNeumann", 3, EmulateTriangular},
    TM = {"triangularMoore", 12, EmulateTriangular},
    H =  {"hexagonal", 6, EmulateHexagonal},
}

-- work out what the string meant
local letters, digits = spec:match("^%s*(%a+)%s*(%d+)%s*$")
if not (letters and nhoods[letters]) then
    g.exit("Unsupported string: "..spec)
end
local nhood, nbors, converter = table.unpack(nhoods[letters])
local n = tonumber(digits)
if n < 2 or n > 255 then
    g.exit("Value of N must lie between 2 and 255.")
end

-- assemble the transitions (one for each possible combination of neighbors)
local transitions = {}
local all = rt.range(n)
local single = {}
for i = 0, n-1 do single[i] = {i} end

local t = {all}

local function add_transitions(i, sum)
    if i > nbors then
        t[i+1] = single[sum % n]
        transitions[#transitions+1] = table.move(t, 1, i+1, 1, {})
    else
        for s = 0, n-1 do
            t[i+1] = single[s]
            add_transitions(i+1, sum+s)
        end
    end
end

g.show("Building rule...")
add_transitions(1, 0)

local rule_name = "Fredkin_mod"..n.."_"..nhood
rule_name = converter(nhood, n, transitions, rule_name..".tree")
g.setrule(rule_name)
g.show("Created "..rule_name..".rule and selected that rule.")
