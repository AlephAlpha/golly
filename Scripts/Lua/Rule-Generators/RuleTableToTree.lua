-- Convert a .table file into a .rule file.
-- Based on RuleTableToTree.py.

local g = golly()
local rt = require "gplus.RuleTree"
local ReadRuleTable = require "gplus.ReadRuleTable".ReadRuleTable
local EmulateTriangular = require "gplus.EmulateTriangular".EmulateTriangular
local EmulateMargolus = require "gplus.EmulateMargolus".EmulateMargolus
local EmulateOneDimensional = require "gplus.EmulateOneDimensional".EmulateOneDimensional
local EmulateHexagonal = require "gplus.EmulateHexagonal".EmulateHexagonal

-- ask user to select .table file
local filename = g.opendialog("Open a rule table to convert:",
                              "Rule tables (*.table)|*.table",
                              g.getdir("rules"))

if #filename == 0 then g.exit() end     -- user hit Cancel

-- add new converters here as they become available:
local Converters = {
    vonNeumann = rt.ConvertRuleTableTransitionsToRuleTree,
    Moore = rt.ConvertRuleTableTransitionsToRuleTree,
    triangularVonNeumann = EmulateTriangular,
    triangularMoore = EmulateTriangular,
    Margolus = EmulateMargolus,
    square4_figure8v = EmulateMargolus,
    square4_figure8h = EmulateMargolus,
    square4_cyclic = EmulateMargolus,
    oneDimensional = EmulateOneDimensional,
    hexagonal = EmulateHexagonal,
}

g.show("Reading from rule table file...")
local n_states, neighborhood, transitions = ReadRuleTable(filename)

if not Converters[neighborhood] then
    g.warn("Unsupported neighborhood: "..neighborhood)
    g.show("")
    g.exit()
end

-- all converters now create a .rule file
g.show("Building rule...")
local rule_name = Converters[neighborhood](neighborhood, n_states, transitions, filename)

g.new(rule_name.."-demo.rle")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.show("Created "..rule_name..".rule and selected that rule.")
