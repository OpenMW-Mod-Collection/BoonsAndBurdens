---@diagnostic disable: need-check-nil, undefined-field
---@omw-context player
local I = require("openmw.interfaces")
local self = require("openmw.self")
local core = require("openmw.core")
local types = require("openmw.types")
local time = require("openmw_aux.time")

local l10n = core.l10n("BoonsAndBurdens")
local rolePeriod = 3 * time.day

local activeModifiers = {}
local damageTargets = {}
local skillStats = {}
local nextRoleTime

local function shuffle(list)
    for i = #list, 2, -1 do
        local j = math.random(i)
        list[i], list[j] = list[j], list[i]
    end
end

local function chooseSkills(skills, count)
    local choices = {}
    for _, skill in ipairs(skills) do
        choices[#choices + 1] = skill
    end
    shuffle(choices)

    local selected = {}
    for i = 1, count do
        selected[i] = choices[i]
    end
    return selected
end

local function getRoleModifiers()
    local classId = types.NPC.record(self).class
    local class = types.NPC.classes.record(classId)
    local majorSkills = class.majorSkills
    local minorSkills = class.minorSkills
    local classSkills = {}
    for _, skill in ipairs(majorSkills) do
        classSkills[skill] = true
    end
    for _, skill in ipairs(minorSkills) do
        classSkills[skill] = true
    end

    local miscSkills = {}
    for skill in pairs(self.type.stats.skills) do
        if not classSkills[skill] then
            miscSkills[#miscSkills + 1] = skill
        end
    end

    local selectedMajor = chooseSkills(majorSkills, 2)
    local selectedMinor = chooseSkills(minorSkills, 4)
    local selectedMisc = chooseSkills(miscSkills, 3)

    return {
        { skill = selectedMajor[1], amount = 20 },
        { skill = selectedMajor[2], amount = -20 },
        { skill = selectedMinor[1], amount = 20 },
        { skill = selectedMinor[2], amount = 20 },
        { skill = selectedMinor[3], amount = -20 },
        { skill = selectedMinor[4], amount = -20 },
        { skill = selectedMisc[1],  amount = 30 },
        { skill = selectedMisc[2],  amount = 30 },
        { skill = selectedMisc[3],  amount = 30 },
    }, selectedMajor[1]
end

local function getSkill(skillName)
    local stat = skillStats[skillName]
    if not stat then
        stat = self.type.stats.skills[skillName](self)
        skillStats[skillName] = stat
    end
    return stat
end

local function enforceDamage()
    for skillName, target in pairs(damageTargets) do
        local stat = getSkill(skillName)
        if stat.damage < target then
            stat.damage = target
        end
    end
end

local function applyModifiers(modifiers)
    for _, entry in ipairs(modifiers or {}) do
        local stat = getSkill(entry.skill)
        if entry.amount > 0 then
            stat.modifier = stat.modifier + entry.amount
        else
            local damage = -entry.amount
            local target = (damageTargets[entry.skill] or 0) + damage
            damageTargets[entry.skill] = target
            if stat.damage < target then
                stat.damage = target
            end
        end
    end
end

local function removeModifiers(modifiers)
    for _, entry in ipairs(modifiers or {}) do
        local stat = getSkill(entry.skill)
        if entry.amount > 0 then
            stat.modifier = stat.modifier - entry.amount
        else
            local damage = -entry.amount
            stat.damage = math.max(0, stat.damage - damage)
            local remaining = (damageTargets[entry.skill] or damage) - damage
            if remaining > 0 then
                damageTargets[entry.skill] = remaining
            else
                damageTargets[entry.skill] = nil
            end
        end
    end
end

local function changeRole()
    removeModifiers(activeModifiers)

    local modifiers, leadingRole = getRoleModifiers()
    applyModifiers(modifiers)
    activeModifiers = modifiers

    self:sendEvent("ShowMessage", {
        message = l10n("msg_methodActor_" .. leadingRole)
    })
end

local function startRoleLoop()
    if not nextRoleTime then
        nextRoleTime = core.getGameTime() + rolePeriod
    end

    time.runRepeatedly(function()
        enforceDamage()

        local now = core.getGameTime()
        if now < nextRoleTime then return end

        changeRole()
        nextRoleTime = now + rolePeriod
    end, 1 * time.second)
end

I.CharacterTraits.addTrait {
    id = "BaB_methodPlayer",
    type = "background",
    name = "Method Player",
    description = (
        "You were never trained in anything. You were hired to be whoever the play needed that week: " ..
        "the duelist, the physician, the thief, the king. You learned your lines, studied your part " ..
        "and became it, because audiences can tell when you're faking. When the week ended you shed " ..
        "the role, and the skills went with it. Now there are no plays, and you still haven't stopped. " ..
        "Every few days you wake up as someone else, with their hands and their habits, and without " ..
        "whatever the last one knew.\n" ..
        "\n" ..
        "+5 Intelligence and Personality\n" ..
        "> Every 3 game days, you change your role\n" ..
        "\n" ..
        "> Two random major skills: one +20 and one -20\n" ..
        "> Four random minor skills: two +20 and two -20\n" ..
        "> Three random miscellaneous skills: +30"
    ),
    doOnce = function()
        local intelligence = self.type.stats.attributes.intelligence(self)
        intelligence.base = intelligence.base + 5

        local personality = self.type.stats.attributes.personality(self)
        personality.base = personality.base + 5
    end,
    onLoad = function()
        startRoleLoop()
    end,
}

local function onSave()
    return {
        modifiers = activeModifiers,
        nextRoleTime = nextRoleTime,
    }
end

local function onLoad(data)
    data = data or {}
    activeModifiers = {}
    damageTargets = {}

    for _, entry in ipairs(data.modifiers or {}) do
        activeModifiers[#activeModifiers + 1] = {
            skill = entry.skill,
            amount = entry.amount,
        }
        if entry.amount < 0 then
            damageTargets[entry.skill] = (damageTargets[entry.skill] or 0) - entry.amount
        end
    end

    nextRoleTime = data.nextRoleTime
    enforceDamage()
end

return {
    engineHandlers = {
        onLoad = onLoad,
        onSave = onSave,
    },
}
