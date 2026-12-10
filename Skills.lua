local _, ns = ...

local Skills = {}
ns.Skills = Skills

-- Nada se sigue por defecto: todo se añade desde la ventana del addon con su ID.
-- Esta tabla solo aporta datos de apoyo para los ID conocidos.
--   cooldown = segundos (solo se usa justo al lanzarla; luego manda lo que diga el juego)
Skills.BUILTIN = {
    {id = 1225469, kind = "spell", cooldown = 23 * 3600},             -- Estudio dedicado
    {id = 18560, kind = "recipe", prof = 197, cooldown = 95 * 3600},  -- Tela lunar
}

-- Líneas de habilidad de las profesiones
Skills.PROFESSIONS = {[164] = true, [165] = true, [171] = true, [197] = true, [202] = true, [333] = true,
    [755] = true, [186] = true, [182] = true, [393] = true, [185] = true, [129] = true, [356] = true}

function Skills.Name(id)
    return C_Spell.GetSpellName(id) or ("#" .. id)
end

function Skills.Icon(id)
    return C_Spell.GetSpellTexture(id) or 134400
end
