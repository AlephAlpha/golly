-- We owe a lot to MCell's implementation of the Margolus neighbourhood. Thanks Mirek!
--
-- Based on convert-MCell-string.py by Tim Hutton <tim.hutton@gmail.com>.

local g = golly()
local rt = require "gplus.RuleTree"
local ReadRuleTable = require "gplus.ReadRuleTable".ReadRuleTable
local EmulateMargolus = require "gplus.EmulateMargolus".EmulateMargolus

-- ask the user for the MCell string to convert (comma-separated works too)
local s = g.getstring(
[[
Enter a specification string.

This can either be an MCell format Margolus string
or just a comma-separated list of the 16 case indices.

See: http://psoup.math.wisc.edu/mcell/rullex_marg.html
]],
"MS,D0;8;4;3;2;5;9;7;1;6;10;11;12;13;14;15", "Enter Margolus specification")    -- defaults to BBM

-- pull out the 16 numeric tokens that tell us what each partition becomes
local becomes = {}
for n in s:gmatch("%d+") do
    if tonumber(n) > 15 then g.exit("Bad number in specification: "..n) end
    becomes[#becomes+1] = tonumber(n)
end
if #becomes ~= 16 then
    g.exit("Specification must have 16 numbers from 0 to 15.")
end

-- construct a rule_name from next case indices
local rule_name = "Margolus-"..table.concat(becomes, "-")
-- ask the user to confirm this name or suggest a more readable one (e.g. "BBM")
rule_name = g.getstring("Enter a name for the rule:", rule_name, "Enter rule name")

-- replace any illegal filename chars with underscores
rule_name = rule_name:gsub("[/\\]", "_")

-- build the rule table, starting with the initial descriptors
local t = {}
t[#t+1] = "# Emulation of Margolus neighbourhood for MCell string:\n# "..s.."\n\n"
t[#t+1] = "# (see: http://psoup.math.wisc.edu/mcell/rullex_marg.html )\n"
t[#t+1] = "#\n"
t[#t+1] = "# Rule table produced by convert-MCell-string.lua, which can\n"
t[#t+1] = "# convert any MCell Margolus specification into a rule table.\n"
t[#t+1] = "#\n"
t[#t+1] = "n_states:2\nneighborhood:Margolus\nsymmetries:none\n\n"

-- the 16 cases of the (two-state) Margolus partition are:
local dot = { [0] =
    "0,0,0,0", "1,0,0,0", "0,1,0,0", "1,1,0,0", "0,0,1,0", "1,0,1,0", "0,1,1,0", "1,1,1,0",
    "0,0,0,1", "1,0,0,1", "0,1,0,1", "1,1,0,1", "0,0,1,1", "1,0,1,1", "0,1,1,1", "1,1,1,1" }
-- cell order: 1  2
--             3  4
-- (see: http://psoup.math.wisc.edu/mcell/rullex_marg.html )

for i = 0, 15 do
    local b = becomes[i+1]
    if i ~= b then
        -- (we can skip no-change transitions)
        t[#t+1] = dot[i].." : "..dot[b].."   # "..i.." -> "..b.."\n"
    end
end

-- write straight into the user's rules folder, so we can call setrule immediately
local tablepath = g.getdir("rules")..rule_name..".table"
rt.writefile(tablepath, table.concat(t))

-- emulate the rule table with tree data in a .rule file
local n_states, neighborhood, transitions = ReadRuleTable(tablepath)
g.show("Building rule...")
rule_name = EmulateMargolus(neighborhood, n_states, transitions, tablepath)
os.remove(tablepath)

g.new(rule_name.."-demo.rle")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.show("Created "..rule_name..".rule and selected that rule.")
