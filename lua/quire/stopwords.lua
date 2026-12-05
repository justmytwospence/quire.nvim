-- Common English function words, never reported as overused.
local words = [[
about above after again against all also always among and any are because been before being below between
both but can could did does doing down during each either else even ever every few for from further had has
have having her here hers herself him himself his how however into its itself just least less like many may
might more most much must myself neither never nor not now off often once only other ours ourselves out over
own same shall she should since some such than that the their theirs them themselves then there these they
this those though through thus too under until upon very was were what when where whether which while who
whom whose why will with within without would yet you your yours yourself yourselves
]]
local set = {}
for w in words:gmatch("%S+") do
  set[w] = true
end
return set
