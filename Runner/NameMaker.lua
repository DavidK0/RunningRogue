local NameMaker = {}

do
    local seed = os.time() + math.floor((os.clock() or 0) * 100000)
    math.randomseed(seed)
    math.random(); math.random(); math.random()
end

NameMaker.startSyllables = {
    { text = "ka", weight = 8 },
    { text = "ra", weight = 8 },
    { text = "ta", weight = 7 },
    { text = "la", weight = 7 },
    { text = "sa", weight = 7 },
    { text = "ma", weight = 7 },
    { text = "na", weight = 7 },
    { text = "za", weight = 3 },
    { text = "va", weight = 5 },
    { text = "da", weight = 6 },
    { text = "el", weight = 5 },
    { text = "ar", weight = 6 },
    { text = "or", weight = 5 },
    { text = "ul", weight = 3 },
    { text = "ir", weight = 4 },
    { text = "an", weight = 6 },
    { text = "bel", weight = 3 },
    { text = "tor", weight = 3 },
    { text = "val", weight = 4 },
}

NameMaker.middleSyllables = {
    { text = "ra", weight = 7 },
    { text = "na", weight = 7 },
    { text = "la", weight = 7 },
    { text = "ta", weight = 6 },
    { text = "ri", weight = 5 },
    { text = "mi", weight = 4 },
    { text = "sa", weight = 5 },
    { text = "va", weight = 4 },
    { text = "li", weight = 5 },
    { text = "no", weight = 4 },
    { text = "dor", weight = 2 },
    { text = "mir", weight = 2 },
    { text = "len", weight = 3 },
    { text = "var", weight = 2 },
    { text = "rin", weight = 3 },
}

NameMaker.endSyllables = {
    { text = "n", weight = 7 },
    { text = "r", weight = 6 },
    { text = "s", weight = 5 },
    { text = "th", weight = 3 },
    { text = "d", weight = 4 },
    { text = "k", weight = 2 },
    { text = "m", weight = 4 },
    { text = "l", weight = 5 },
    { text = "ron", weight = 3 },
    { text = "dor", weight = 2 },
    { text = "len", weight = 3 },
    { text = "ric", weight = 2 },
    { text = "son", weight = 3 },
    { text = "mar", weight = 2 },
    { text = "tis", weight = 2 },
}

NameMaker.usedNames = {}

local vowels = {
    a = true, e = true, i = true, o = true, u = true
}

local function isVowel(char)
    return char and vowels[char:lower()] or false
end

function NameMaker.weightedRandom(list)
    local total = 0
    for i = 1, #list do
        total = total + list[i].weight
    end

    local roll = math.random() * total
    local sum = 0

    for i = 1, #list do
        sum = sum + list[i].weight
        if roll <= sum then
            return list[i].text
        end
    end

    return list[#list].text
end

function NameMaker.capitalize(str)
    return (str:gsub("^%l", string.upper))
end

function NameMaker.joinParts(a, b)
    if not a or a == "" then
        return b or ""
    end
    if not b or b == "" then
        return a
    end

    local lastA = a:sub(-1)
    local firstB = b:sub(1, 1)

    -- Avoid doubled letters like "Rara" -> "Rara" is fine,
    -- but "Lal-la" style collisions become smoother.
    if lastA:lower() == firstB:lower() then
        b = b:sub(2)
        firstB = b:sub(1, 1)
    end

    -- Smooth awkward vowel-vowel joins by inserting a consonant bridge sometimes.
    if isVowel(lastA) and isVowel(firstB) then
        local bridges = { "l", "n", "r" }
        b = bridges[math.random(#bridges)] .. b
    end

    return a .. b
end

function NameMaker.buildName(pattern)
    local name = ""

    for i = 1, #pattern do
        local partType = pattern[i]
        local syllable

        if partType == "start" then
            syllable = NameMaker.weightedRandom(NameMaker.startSyllables)
        elseif partType == "middle" then
            syllable = NameMaker.weightedRandom(NameMaker.middleSyllables)
        elseif partType == "end" then
            syllable = NameMaker.weightedRandom(NameMaker.endSyllables)
        end

        name = NameMaker.joinParts(name, syllable)
    end

    return NameMaker.capitalize(name)
end

function NameMaker.generateFirstName()
    local patterns = {
        { "start", "end" },
        { "start", "middle", "end" },
        { "start", "middle", "middle", "end" },
    }

    local weights = { 35, 50, 15 }
    local pattern = NameMaker.pickWeightedPattern(patterns, weights)

    return NameMaker.buildName(pattern)
end

function NameMaker.generateLastName()
    local patterns = {
        { "start", "middle", "end" },
        { "start", "middle", "middle", "end" },
        { "start", "end" },
    }

    local weights = { 50, 30, 20 }
    local pattern = NameMaker.pickWeightedPattern(patterns, weights)

    return NameMaker.buildName(pattern)
end

function NameMaker.pickWeightedPattern(patterns, weights)
    local total = 0
    for i = 1, #weights do
        total = total + weights[i]
    end

    local roll = math.random() * total
    local sum = 0

    for i = 1, #weights do
        sum = sum + weights[i]
        if roll <= sum then
            return patterns[i]
        end
    end

    return patterns[#patterns]
end

function NameMaker.generateName()
    for _ = 1, 20 do
        local fullName = NameMaker.generateFirstName() .. " " .. NameMaker.generateLastName()

        if not NameMaker.usedNames[fullName] then
            NameMaker.usedNames[fullName] = true
            return fullName
        end
    end

    return NameMaker.generateFirstName() .. " " .. NameMaker.generateLastName()
end

return NameMaker