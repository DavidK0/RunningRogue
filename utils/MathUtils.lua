local MathUtils = {}

function MathUtils.clamp(x, lo, hi)
    return math.max(lo, math.min(hi, x))
end

return MathUtils