-- Word and phrase lists for the prose checks. Data only; keys are lowercase.
local M = {}

local function trim(s)
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function map(str)
  local t = {}
  for entry in str:gmatch("[^,]+") do
    local k, v = entry:match("^(.-)=(.*)$")
    if k then
      v = trim(v)
      if v == '""' then
        v = ""
      end
      t[trim(k)] = v
    end
  end
  return t
end

local function list(str)
  local t = {}
  for entry in str:gmatch("[^,]+") do
    t[#t + 1] = trim(entry)
  end
  return t
end

local function set(str)
  local t = {}
  for w in str:gmatch("%S+") do
    t[w] = true
  end
  return t
end

-- Splits entries into single words (a set) and multi-word phrases (a list).
local function split(entries)
  local words, phrases = {}, {}
  for _, e in ipairs(entries) do
    if e:find(" ", 1, true) then
      phrases[#phrases + 1] = e
    else
      words[e] = true
    end
  end
  return words, phrases
end

M.complex = map([[abundance=plenty, accelerate=speed up, accentuate=stress, accompany=go with, accomplish=do,
accordingly=so, accrue=add, accurate=correct, acquiesce=agree, acquire=get, additional=more, advantageous=helpful,
advise=tell, aggregate=total, allocate=divide, anticipate=expect, apparent=clear, appreciable=many,
approximately=about, ascertain=find out, assistance=help, attain=meet, attempt=try, commence=begin, component=part,
comprise=form, concerning=about, consequently=so, constitute=make up, currently=now, deem=think, demonstrate=show,
denote=show, depart=leave, designate=choose, disseminate=spread, elucidate=explain, employ=use, endeavor=try,
enumerate=count, equitable=fair, equivalent=equal, evident=clear, expedite=hurry, expeditious=fast, facilitate=ease,
feasible=possible, finalize=finish, forfeit=lose, frequently=often, furnish=give, heretofore=until now, herein=here,
identical=same, impacted=affected, implement=carry out, indicate=show, initial=first, initiate=start, magnitude=size,
methodology=method, minimize=cut, modify=change, necessitate=need, notify=tell, numerous=many, obligate=bind,
obtain=get, optimal=best, parameters=limits, possess=have, preclude=prevent, previously=before, prioritize=rank,
proficiency=skill, promulgate=issue, purchase=buy, regarding=about, relocate=move, remainder=rest,
remuneration=pay, reside=live, retain=keep, solicit=ask for, subsequent=later, subsequently=later,
substantial=large, sufficient=enough, terminate=end, transmit=send, utilization=use, utilize=use,
validate=confirm, viable=workable, visualize=picture]])

M.wordy = map([[a large number of=many, a majority of=most, a number of=some, along the lines of=like,
as a means of=to, as a result of=because of, at all times=always, at the present time=now,
at this point in time=now, by means of=by, despite the fact that=although, due to the fact that=because,
during the course of=during, for the purpose of=to, has the ability to=can, in a timely manner=promptly,
in close proximity to=near, in order to=to, in spite of the fact that=although, in the event that=if,
in the near future=soon, in view of the fact that=because, is able to=can, it is important to note that="",
on a daily basis=daily, owing to the fact that=because, prior to=before, subsequent to=after,
until such time as=until, with regard to=about, with respect to=about, in regard to=about, in terms of=""]])

local nominal = map([[make a decision=decide, come to a conclusion=conclude, reach a conclusion=conclude,
give consideration to=consider, take into consideration=consider, conduct an investigation=investigate,
conduct an analysis=analyze, perform an analysis=analyze, make an assumption=assume,
make a recommendation=recommend, provide assistance=help, make an attempt=try, have a discussion=discuss,
make a choice=choose, give a description=describe, make reference to=refer to, make use of=use,
make an adjustment=adjust, is dependent on=depends on, is indicative of=indicates,
is in agreement with=agrees with, have a tendency to=tend to, take action=act, make an improvement=improve,
give an explanation=explain, make a payment=pay, make a statement=say]])

M.verb_forms = {
  make = { "made", "makes", "making" },
  come = { "came", "comes", "coming" },
  reach = { "reached", "reaches", "reaching" },
  give = { "gave", "gives", "giving", "given" },
  take = { "took", "takes", "taking", "taken" },
  conduct = { "conducted", "conducts", "conducting" },
  perform = { "performed", "performs", "performing" },
  provide = { "provided", "provides", "providing" },
  have = { "has", "had", "having" },
  is = { "are", "was", "were" },
}

for phrase, alt in pairs(nominal) do
  M.wordy[phrase] = alt
  local first, rest = phrase:match("^(%S+) (.*)$")
  for _, form in ipairs(M.verb_forms[first] or {}) do
    M.wordy[form .. " " .. rest] = alt
  end
end

M.redundant = map([[absolutely essential=essential, added bonus=bonus, advance planning=planning,
advance warning=warning, basic fundamentals=fundamentals, brief summary=summary, close proximity=proximity,
collaborate together=collaborate, combine together=combine, completely eliminate=eliminate,
completely finished=finished, consensus of opinion=consensus, each and every=each, end result=result,
exact same=same, final outcome=outcome, first and foremost=first, free gift=gift, future plans=plans,
general consensus=consensus, join together=join, joint collaboration=collaboration, merge together=merge,
mutual cooperation=cooperation, new innovation=innovation, past experience=experience, past history=history,
plan ahead=plan, postpone until later=postpone, repeat again=repeat, revert back=revert, return back=return,
still remains=remains, sum total=total, true fact=fact, unexpected surprise=surprise, very unique=unique,
most unique=unique, whether or not=whether, reason why=reason, over exaggerate=exaggerate,
may possibly=may, might possibly=might, actual fact=fact, ask the question=ask, circle around=circle,
fellow colleague=colleague, personal opinion=opinion, same identical=identical, small in size=small,
unintended mistake=mistake, usual custom=custom, visible to the eye=visible, warn in advance=warn]])

M.cliche_words, M.cliche_phrases = split(list([[a perfect storm, at the end of the day, avoid like the plague,
back to square one, back to the drawing board, best of both worlds, better late than never, bite the bullet,
by and large, circle back, crystal clear, cutting edge, deep dive, easier said than done,
every cloud has a silver lining, few and far between, fit as a fiddle, game changer, game-changer, going forward,
hit the ground running, in the nick of time, in this day and age, it goes without saying, last but not least,
level playing field, light at the end of the tunnel, low-hanging fruit, move the needle, needle in a haystack,
nip it in the bud, on the same page, only time will tell, paradigm shift, push the envelope, read between the lines,
state of the art, state-of-the-art, the elephant in the room, the bottom line, think outside the box, time will tell,
tip of the iceberg, touch base, under the weather, when all is said and done, win-win, writing on the wall,
at this juncture, all things considered, as luck would have it, at the drop of a hat, beat around the bush,
calm before the storm, cool as a cucumber, dead as a doornail, head over heels, in the same boat,
the ball is in your court, thick as thieves, throw caution to the wind, uphill battle, worth its weight in gold,
a blessing in disguise, actions speak louder than words, add insult to injury, all in all]]))

M.hedge_words, M.hedge_phrases = split(list([[seems, seem, seemed, appears, appear, appeared, perhaps, maybe,
arguably, possibly, probably, presumably, apparently, supposedly, somewhat, fairly, relatively, rather, somehow,
generally, mostly, largely, sort of, kind of, a bit, a little, more or less, to some extent, in a sense, i think,
i believe, i feel, i guess, i suppose, in my opinion, tend to, tends to]]))

M.filler_words, M.filler_phrases = split(list([[very, really, just, quite, actually, basically, simply, literally,
totally, completely, absolutely, extremely, incredibly, highly, truly, definitely, certainly, obviously, clearly,
honestly, essentially, virtually, of course, needless to say]]))

M.filter = set([[saw see sees seeing heard hear hears felt feel feels noticed notice notices realized realize
realizes watched wondered decided knew thought seemed looked smelled tasted sensed]])

M.glue = set([[a an the of to in on at for by with from into onto about as is are was were be been being am it its
this that these those and or but nor so if then than there here which who whom whose what when where why how do
does did have has had will would shall should can could may might must i me my we us our you your he him his she
her they them their not no]])

M.be = set("am is are was were be been being")

M.irregular = set([[born bought brought built caught chosen done drawn driven eaten fallen felt forgotten found
given gone held hidden known laid led left lost made meant met paid put read run said seen sent set shown shut sold
spent spoken stolen taken taught thought told understood won worn written]])

M.not_participles = set("need speed seed weed indeed hundred bleed breed feed greed proceed succeed exceed")

M.adverb_exceptions = set([[only family reply early likely apply supply belly holy ugly july italy fly rely ally
bully daily weekly monthly yearly friendly lovely lonely lively costly silly jelly hourly elderly]])

return M
