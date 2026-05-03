-- This is a Lua implementation of the W'BAL-INT model from Skiba et al. 2012, which tracks the balance of W' (anaerobic work capacity) over time based on power output relative to critical power. The model accounts for both expenditure of W' when power is above critical power and recovery of W' at all times, using an exponential recovery function with a time constant that depends on the current power output.

local SkibaWPrime = {}
SkibaWPrime.__index = SkibaWPrime

SkibaWPrime.alpha = 2.5

function SkibaWPrime.new(config)
    local self = setmetatable({}, SkibaWPrime)

    self.critical_power_w = config.critical_power_w or 200                    -- watts
    self.W_prime_total = config.w_prime_total or 20000 -- joules
    self.W_prime_balance = self.W_prime_total
    self.exhausted = false

    self.time_s = 0.0

    -- Stores above-critical_power_w expenditure events:
    -- { t = event_time_seconds, w = joules_expended }
    self.expenditures = {}
    self.unrecovered_debt = 0.0

    return self
end

-- Helper function to calculate the recovery time constant tau based on the current power output relative to critical power, using the exponential formula from Skiba et al. 2012. The time constant tau determines how quickly W' recovers when the power output is below critical power.
local function recovery_tau(critical_power_w, power_w)
    local dcp_w = critical_power_w - power_w
    return 546 * math.exp(-0.01 * dcp_w) + 316
end

-- Updates the W' balance based on the current power output and the passage of time.
function SkibaWPrime:update(dt_s, power_w)
    if dt_s == nil or dt_s <= 0 then
        return
    end

    self.time_s = self.time_s + dt_s

    local tau = recovery_tau(self.critical_power_w, power_w)
    local decay = math.exp(-dt_s / tau)

    -- First recover the existing unrecovered W′ debt
    self.unrecovered_debt = self.unrecovered_debt * decay

    -- Then add new expenditure if power is above CP
    if power_w > self.critical_power_w then
        local ratio = power_w / self.critical_power_w
        local depletion_rate_w = (self.critical_power_w / self.alpha) * (ratio^self.alpha - 1.0)
        local wexp_j = depletion_rate_w * dt_s
        self.unrecovered_debt = self.unrecovered_debt + wexp_j
    end

    -- Clamp
    if self.unrecovered_debt < 0 then
        self.unrecovered_debt = 0
    elseif self.unrecovered_debt > self.W_prime_total then
        self.unrecovered_debt = self.W_prime_total
    end

    self.W_prime_balance = self.W_prime_total - self.unrecovered_debt
    self.exhausted = (self.W_prime_balance <= 0)
end

-- Returns the current W' balance as a fraction of total capacity (between 0 and 1).
function SkibaWPrime:get_balance_fraction()
    return self.W_prime_balance / self.W_prime_total
end
-- Returns the current W' balance as a fraction of total capacity (between 0 and 1), which can be interpreted as the "freshness" of the runner's anaerobic energy reserve.
function SkibaWPrime:get_freshness()
    return self.W_prime_balance / self.W_prime_total
end

-- Resets the W' balance to full capacity and clears all expenditure history, effectively "refilling" the runner's anaerobic energy reserve and marking them as not exhausted.
function SkibaWPrime:reset()
    self.W_prime_balance = self.W_prime_total
    self.exhausted = false
    self.time_s = 0.0
    self.expenditures = {}
    self.unrecovered_debt = 0.0
end

return SkibaWPrime