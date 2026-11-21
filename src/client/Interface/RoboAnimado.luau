--!strict
-- Esqueleto procedural para os robôs montados com peças (Esqueleto + Cabeca/Tronco/Bracos/Pernas).
-- Cada Part é ligada a uma junta pelo nome (ex.: Antebraco_Esq -> antebraço esquerdo), então QUALQUER
-- combinação de peças se adapta às animações sem precisar de rig próprio.
-- Hierarquia: pélvis -> cintura (tronco) -> pescoço (cabeça) / ombros -> cotovelos;
--             pélvis -> quadris -> joelhos.
-- A cada quadro calculamos ângulos-alvo por estado, suavizamos e movemos todas as peças com BulkMoveTo.

local RoboAnimado = {}
RoboAnimado.__index = RoboAnimado

local rad = math.rad
local sin = math.sin
local abs = math.abs

-- peças que pertencem à parte de baixo do braço / da perna
local ANTEBRACO = { "Cotovelo", "Antebraco", "Mao", "Punho", "Garra", "Pistao" }
local CANELA = { "Joelho", "Canela", "Pe", "Esteira", "Roda", "FaixaVelocidade" }

local function comeca(nome: string, lista: { string }): boolean
	for _, p in lista do
		if string.sub(nome, 1, #p) == p then
			return true
		end
	end
	return false
end

local function lado(nome: string): string?
	if string.find(nome, "_Esq") then
		return "Esq"
	elseif string.find(nome, "_Dir") then
		return "Dir"
	end
	return nil
end

-- grupo de cada peça
local function grupoDe(p: BasePart): string
	local nome = p.Name
	local modelo = p.Parent and p.Parent.Name or ""
	local s = lado(nome)
	if modelo == "Esqueleto" then
		if nome == "Pescoco" then
			return "Cabeca"
		elseif nome == "Coluna" then
			return "Tronco"
		elseif s and string.sub(nome, 1, 5) == "Ombro" then
			return "Braco" .. s
		elseif s and string.find(nome, "Quadril") then
			return "Coxa" .. s
		end
		return "Pelvis"
	end
	if string.sub(modelo, 1, 6) == "Cabeca" then
		return "Cabeca"
	elseif string.sub(modelo, 1, 6) == "Tronco" then
		return "Tronco"
	elseif string.sub(modelo, 1, 6) == "Bracos" and s then
		return (comeca(nome, ANTEBRACO) and "Antebraco" or "Braco") .. s
	elseif string.sub(modelo, 1, 6) == "Pernas" and s then
		return (comeca(nome, CANELA) and "Canela" or "Coxa") .. s
	elseif string.sub(modelo, 1, 4) == "Arma" then
		return "AntebracoDir" -- arma presa na mão direita
	end
	return "Tronco"
end

local JUNTAS = { "Pelvis", "Cintura", "Pescoco", "OmbroEsq", "OmbroDir", "CotoveloEsq", "CotoveloDir", "QuadrilEsq", "QuadrilDir", "JoelhoEsq", "JoelhoDir" }

-- modelo: robô já montado e escalado. O pivô do modelo é a base (pés no chão).
function RoboAnimado.novo(modelo: Model)
	local self = setmetatable({}, RoboAnimado)
	local raiz = modelo:GetPivot()
	local inv = raiz:Inverse()
	self.Modelo = modelo
	self.Pecas = {} :: { BasePart }
	self.Repouso = {} :: { CFrame }
	self.Grupo = {} :: { string }
	local function pos(nome: string): Vector3?
		local p = modelo:FindFirstChild(nome, true)
		if p and p:IsA("BasePart") then
			return (inv * p.CFrame).Position
		end
		return nil
	end
	for _, d in modelo:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(self.Pecas, d)
			table.insert(self.Repouso, inv * d.CFrame)
			table.insert(self.Grupo, grupoDe(d))
			d.Anchored = true
		end
	end
	local esc = modelo:GetScale()
	-- pontos das juntas (espaço do robô, em repouso)
	local ombroE = pos("Ombro_Esq") or Vector3.new(-1.55, 5, 0) * esc
	local ombroD = pos("Ombro_Dir") or Vector3.new(1.55, 5, 0) * esc
	local quadE = pos("JuntaQuadril_Esq") or Vector3.new(-0.65, 2.6, 0) * esc
	local quadD = pos("JuntaQuadril_Dir") or Vector3.new(0.65, 2.6, 0) * esc
	self.Pivo = {
		Pelvis = pos("Quadril") or Vector3.new(0, 3, 0) * esc,
		Cintura = pos("Coluna") or Vector3.new(0, 3.9, 0) * esc,
		Pescoco = (pos("Pescoco") or Vector3.new(0, 5.75, 0) * esc) - Vector3.new(0, 0.2 * esc, 0),
		OmbroEsq = ombroE,
		OmbroDir = ombroD,
		CotoveloEsq = pos("Cotovelo_Esq") or ombroE - Vector3.new(0, 1.45 * esc, 0),
		CotoveloDir = pos("Cotovelo_Dir") or ombroD - Vector3.new(0, 1.45 * esc, 0),
		QuadrilEsq = quadE,
		QuadrilDir = quadD,
		JoelhoEsq = pos("Joelho_Esq") or quadE - Vector3.new(0, 1.45 * esc, 0),
		JoelhoDir = pos("Joelho_Dir") or quadD - Vector3.new(0, 1.45 * esc, 0),
	}
	self.Esc = esc
	-- ângulos atuais (x = frente/trás, y = giro, z = lado) e deslocamento da pélvis
	self.Ang = {} :: { [string]: Vector3 }
	for _, j in JUNTAS do
		self.Ang[j] = Vector3.zero
	end
	self.Desloc = Vector3.zero
	self.Recuo = 0
	self.RecuoTipo = "Meio"
	self.RecuoLado = 1
	return self
end

-- ===== poses =====
-- Convenção: X positivo = levar braço/perna para FRENTE (cotovelo/joelho: dobrar).
local function guarda(alvo: { [string]: Vector3 }, t: number)
	local resp = sin(t * 2.2) * 2
	alvo.OmbroEsq = Vector3.new(rad(38 + resp), 0, rad(-12))
	alvo.OmbroDir = Vector3.new(rad(30 + resp), 0, rad(12))
	alvo.CotoveloEsq = Vector3.new(rad(95), 0, 0)
	alvo.CotoveloDir = Vector3.new(rad(100), 0, 0)
	alvo.QuadrilEsq = Vector3.new(rad(14), 0, rad(-6))
	alvo.QuadrilDir = Vector3.new(rad(-10), 0, rad(6))
	alvo.JoelhoEsq = Vector3.new(rad(-18), 0, 0)
	alvo.JoelhoDir = Vector3.new(rad(-14), 0, 0)
	alvo.Cintura = Vector3.new(rad(4), rad(-10), 0)
end

local function curva(p: number, a: number, b: number): number -- 0..1 entre a e b
	return math.clamp((p - a) / (b - a), 0, 1)
end

-- ===== golpes da luta 2.0 =====
-- fases de um golpe: preparo (w) -> impacto (h) -> segura -> volta (r). k = extensão (0..1)
local function fases(p: number, tp: number, pesado: boolean): (number, number, number, number, number)
	local w = curva(p, 0, tp * 0.55)
	local h = curva(p, tp * 0.55, tp)
	local segura = pesado and 0.1 or 0.05
	local volta = pesado and 0.24 or 0.16
	local r = curva(p, tp + segura, tp + segura + volta)
	local k = h * (1 - r)
	local wk = w * (1 - h)
	return w, h, r, k, wk
end

-- duração total da animação de um golpe (depois disso volta à guarda)
function RoboAnimado.duracaoGolpe(tp: number, pesado: boolean): number
	return tp + (pesado and 0.34 or 0.21)
end

local function v3(x: number, y: number, z: number): Vector3
	return Vector3.new(rad(x), rad(y), rad(z))
end

-- mistura: guarda -> A (preparo) -> B (impacto) -> guarda (volta)
local function mistura(guardaV: Vector3, a: Vector3, b: Vector3, w: number, h: number, r: number): Vector3
	return guardaV:Lerp(a, w):Lerp(b, h):Lerp(guardaV, r)
end

local function poseGolpe(alvo: { [string]: Vector3 }, id: string, p: number, tp: number, pesado: boolean, esc: number): Vector3
	local w, h, r, k, wk = fases(p, tp, pesado)
	local H = pesado and 1 or 0
	local desloc = Vector3.zero
	if id == "SocoEsq" or id == "SocoDir" then
		-- jab confiante: puxa um pouco, estica reto, gira a cintura junto (PA!)
		local s = id == "SocoDir" and "Dir" or "Esq"
		local o = s == "Dir" and "Esq" or "Dir"
		local sg = s == "Dir" and 1 or -1
		alvo["Ombro" .. s] = v3(40 - (12 + 35 * H) * wk + (52 + 6 * H) * k, 0, sg * (12 + 10 * wk - 16 * k))
		alvo["Cotovelo" .. s] = v3(100 + 22 * wk - 102 * k, 0, 0)
		alvo["Ombro" .. o] = v3(50, 0, -sg * 16)
		alvo["Cotovelo" .. o] = v3(120, 0, 0)
		alvo.Cintura = v3(6 * k + 8 * H * k, sg * (-(14 + 30 * H) * wk + (34 + 20 * H) * k), 0)
		alvo.Pescoco = v3(0, -sg * 22 * k, 0)
		alvo.QuadrilEsq = v3(18 + 18 * H * k, 0, -6)
		alvo.QuadrilDir = v3(-10 - 10 * H * k, 0, 6)
		alvo.JoelhoEsq = v3(-25 - 20 * H * k, 0, 0)
		alvo.JoelhoDir = v3(-18, 0, 0)
		desloc = Vector3.new(0, (-0.16 - 0.25 * H * k) * esc, -(0.45 + 0.7 * H) * k * esc)
	elseif id == "ChuteEsq" or id == "ChuteDir" then
		-- chute frontal: recolhe o joelho e estica a perna; o corpo vai para trás para equilibrar
		local s = id == "ChuteDir" and "Dir" or "Esq"
		local o = s == "Dir" and "Esq" or "Dir"
		local sg = s == "Dir" and 1 or -1
		local erguida = math.min(1, w) * (1 - r)
		alvo["Quadril" .. s] = v3((92 + 15 * H) * erguida, sg * 12 * H * k, sg * 6 * erguida)
		alvo["Joelho" .. s] = v3(-8 - 105 * wk, 0, 0)
		alvo["Quadril" .. o] = v3(-12 * erguida, 0, -sg * 6)
		alvo["Joelho" .. o] = v3(-22 - 10 * erguida, 0, 0)
		alvo.Cintura = v3(-(22 + 10 * H) * erguida, sg * (8 + 30 * H) * k, 0)
		alvo.OmbroEsq = v3(30, 0, -(20 + 20 * erguida))
		alvo.OmbroDir = v3(30, 0, 20 + 20 * erguida)
		alvo.CotoveloEsq = v3(95, 0, 0)
		alvo.CotoveloDir = v3(95, 0, 0)
		alvo.Pescoco = v3(14 * erguida, 0, 0)
		desloc = Vector3.new(0, 0.12 * erguida * esc, -(0.35 + 0.6 * H) * k * esc)
	elseif id == "Corte1" or id == "Corte2" then
		-- espadada diagonal: 1 = de cima-direita para baixo-esquerda; 2 = de cima-esquerda para baixo-direita
		local ida = id == "Corte1"
		local gO, gC, gT = alvo.OmbroDir, alvo.CotoveloDir, alvo.Cintura
		-- (ângulos do corte 2 calculados para a mão subir acima do ombro esquerdo com a lâmina para cima)
		local A = ida and v3(155 + 15 * H, 0, 38) or v3(110 + 10 * H, -20, -90)
		local B = ida and v3(28, 0, -42) or v3(0, -60, -30)
		alvo.OmbroDir = mistura(gO, A, B, w, h, r)
		alvo.CotoveloDir = mistura(gC, v3(ida and 55 or 20, 0, 0), v3(ida and 12 or 30, 0, 0), w, h, r)
		alvo.Cintura = mistura(gT, v3(-6, ida and -28 or 35, 0), v3(14 + 8 * H, ida and 36 or -32, 0), w, h, r)
		alvo.OmbroEsq = v3(35, 0, -28)
		alvo.CotoveloEsq = v3(90, 0, 0)
		alvo.Pescoco = v3(0, (ida and -18 or 18) * k, 0)
		alvo.QuadrilEsq = v3(20 + 15 * H * k, 0, -8)
		alvo.QuadrilDir = v3(-12, 0, 8)
		alvo.JoelhoEsq = v3(-28 - 15 * H * k, 0, 0)
		alvo.JoelhoDir = v3(-20, 0, 0)
		desloc = Vector3.new(0, (-0.2 - 0.25 * H * k) * esc, -(0.5 + 0.6 * H) * k * esc)
	elseif id == "Estocada" then
		-- recolhe a espada na cintura e enfia no meio da barriga, avançando
		local gO, gC, gT = alvo.OmbroDir, alvo.CotoveloDir, alvo.Cintura
		alvo.OmbroDir = mistura(gO, v3(40, 0, 22), v3(88, 0, -6), w, h, r)
		alvo.CotoveloDir = mistura(gC, v3(128, 0, 0), v3(0, 0, 0), w, h, r)
		alvo.Cintura = mistura(gT, v3(-4, -36, 0), v3(16, 26, 0), w, h, r)
		alvo.OmbroEsq = v3(20, 0, -45 * k - 15)
		alvo.CotoveloEsq = v3(60, 0, 0)
		alvo.QuadrilEsq = v3(18 + 32 * k, 0, -8)
		alvo.JoelhoEsq = v3(-25 - 35 * k, 0, 0)
		alvo.QuadrilDir = v3(-10 - 22 * k, 0, 8)
		alvo.JoelhoDir = v3(-18, 0, 0)
		desloc = Vector3.new(0, (-0.2 - 0.35 * k) * esc, -1.4 * k * esc)
	end
	return desloc
end

-- ctx: Estado, Desde (s no estado), Andando (0..1), Bloq, Hab, Floreio, Fim,
--      Ataque, Pesado, Preparo, AtqT (s desde o golpe), Armado, DesvioLado, DesvioT, PuloT, EsquivaLocal (Vector3)
function RoboAnimado:atualizar(base: CFrame, dt: number, t: number, ctx: any)
	local alvo: { [string]: Vector3 } = {}
	for _, j in JUNTAS do
		alvo[j] = Vector3.zero
	end
	local desloc = Vector3.zero
	local rapidez = 16
	local e = ctx.Estado
	local p = ctx.Desde or 0
	local esc = self.Esc
	guarda(alvo, t)
	if ctx.Armado then
		-- guarda com espada: mão direita mais alta, lâmina para cima
		alvo.OmbroDir = v3(55, 0, 10)
		alvo.CotoveloDir = v3(78, 0, 0)
	end
	local golpeAtivo = ctx.Ataque ~= nil and ctx.AtqT ~= nil and ctx.AtqT < RoboAnimado.duracaoGolpe(ctx.Preparo or 0.1, ctx.Pesado == true)

	if ctx.Fim == "Vitoria" then
		-- comemoração: braços para cima, pulinhos
		local pulo = abs(sin(t * 6))
		alvo.OmbroEsq = Vector3.new(rad(170), 0, rad(-25))
		alvo.OmbroDir = Vector3.new(rad(170), 0, rad(25))
		alvo.CotoveloEsq = Vector3.new(rad(20 + 30 * pulo), 0, 0)
		alvo.CotoveloDir = Vector3.new(rad(20 + 30 * pulo), 0, 0)
		alvo.Pescoco = Vector3.new(rad(-15), 0, 0)
		alvo.QuadrilEsq, alvo.QuadrilDir = Vector3.zero, Vector3.zero
		alvo.JoelhoEsq, alvo.JoelhoDir = Vector3.zero, Vector3.zero
		desloc = Vector3.new(0, pulo * 0.8 * esc, 0)
	elseif ctx.Fim == "Derrota" and e ~= "Caindo" then
		-- cabisbaixo, joelhos no chão
		alvo.Cintura = Vector3.new(rad(35), 0, 0)
		alvo.Pescoco = Vector3.new(rad(35), 0, 0)
		alvo.OmbroEsq = Vector3.new(rad(-5), 0, rad(-8))
		alvo.OmbroDir = Vector3.new(rad(-5), 0, rad(8))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(10), 0, 0), Vector3.new(rad(10), 0, 0)
		alvo.QuadrilEsq = Vector3.new(rad(70), 0, 0)
		alvo.QuadrilDir = Vector3.new(rad(70), 0, 0)
		alvo.JoelhoEsq = Vector3.new(rad(-110), 0, 0)
		alvo.JoelhoDir = Vector3.new(rad(-110), 0, 0)
		desloc = Vector3.new(0, -1.3 * esc, 0)
		rapidez = 5
	elseif e == "Caindo" then
		rapidez = 26
		local f = t * 22
		alvo.OmbroEsq = Vector3.new(rad(120 + 60 * sin(f)), 0, rad(-70))
		alvo.OmbroDir = Vector3.new(rad(120 - 60 * sin(f)), 0, rad(70))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(30), 0, 0), Vector3.new(rad(30), 0, 0)
		alvo.QuadrilEsq = Vector3.new(rad(40 * sin(f * 0.8)), 0, rad(-20))
		alvo.QuadrilDir = Vector3.new(rad(-40 * sin(f * 0.8)), 0, rad(20))
		alvo.JoelhoEsq, alvo.JoelhoDir = Vector3.new(rad(-50), 0, 0), Vector3.new(rad(-50), 0, 0)
		alvo.Pescoco = Vector3.new(rad(-30), 0, 0)
	elseif e == "Atordoado" then
		rapidez = 26
		local w = sin(t * 26)
		alvo.Pescoco = Vector3.new(rad(-24), 0, rad(10 * w))
		alvo.Cintura = Vector3.new(rad(-14), rad(8 * w), rad(5 * w))
		alvo.OmbroEsq = Vector3.new(rad(5), 0, rad(-45 - 10 * w))
		alvo.OmbroDir = Vector3.new(rad(5), 0, rad(45 + 10 * w))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(35), 0, 0), Vector3.new(rad(35), 0, 0)
		alvo.JoelhoEsq = Vector3.new(rad(-25), 0, 0)
		alvo.JoelhoDir = Vector3.new(rad(-12), 0, 0)
	elseif e == "Esquivando" then
		-- arrancada: o corpo inclina para onde vai, perna de trás esticada
		rapidez = 34
		local d = ctx.EsquivaLocal or Vector3.new(0, 0, 1)
		local frente = -d.Z
		alvo.Cintura = Vector3.new(rad(26 * frente), 0, rad(-26 * d.X))
		alvo.Pescoco = Vector3.new(rad(-10 * frente), 0, 0)
		alvo.OmbroEsq = Vector3.new(rad(20 - 30 * frente), 0, rad(-50))
		alvo.OmbroDir = Vector3.new(rad(20 - 30 * frente), 0, rad(50))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(60), 0, 0), Vector3.new(rad(60), 0, 0)
		alvo.QuadrilEsq = Vector3.new(rad(45 * frente + 20), 0, rad(-18))
		alvo.QuadrilDir = Vector3.new(rad(-45 * frente - 10), 0, rad(18))
		alvo.JoelhoEsq = Vector3.new(rad(-70), 0, 0)
		alvo.JoelhoDir = Vector3.new(rad(-30), 0, 0)
		desloc = Vector3.new(0, -0.75 * esc, 0)
	elseif e == "Habilidade" then
		rapidez = 30
		if ctx.Hab == "PulsoEletrico" then
			local k = curva(p, 0, 0.12)
			alvo.OmbroDir = Vector3.new(rad(90 * k + 30), 0, rad(-5))
			alvo.CotoveloDir = Vector3.new(rad(100 - 100 * k), 0, 0)
			alvo.OmbroEsq = Vector3.new(rad(70), 0, rad(-25))
			alvo.CotoveloEsq = Vector3.new(rad(80), 0, 0)
			alvo.Cintura = Vector3.new(rad(-4), rad(25 * k), 0)
			desloc = Vector3.new(0, -0.3 * esc, 0.4 * k * esc)
		else
			-- golpe pesado: recolhe e avança com os dois braços
			local avanco = curva(p, 0.06, 0.2)
			local braco = rad(-40 + 130 * avanco)
			alvo.OmbroEsq = Vector3.new(braco, 0, rad(-8))
			alvo.OmbroDir = Vector3.new(braco, 0, rad(8))
			alvo.CotoveloEsq = Vector3.new(rad(60 - 55 * avanco), 0, 0)
			alvo.CotoveloDir = Vector3.new(rad(60 - 55 * avanco), 0, 0)
			alvo.Cintura = Vector3.new(rad(-10 + 40 * avanco), 0, 0)
			alvo.QuadrilEsq = Vector3.new(rad(45 * avanco), 0, 0)
			alvo.QuadrilDir = Vector3.new(rad(-35 * avanco), 0, 0)
			alvo.JoelhoEsq = Vector3.new(rad(-30), 0, 0)
			alvo.JoelhoDir = Vector3.new(rad(-20 * avanco), 0, 0)
			desloc = Vector3.new(0, -0.4 * esc, -1.2 * avanco * esc)
		end
	elseif golpeAtivo then
		rapidez = ctx.Pesado and 34 or 46
		desloc = poseGolpe(alvo, ctx.Ataque, ctx.AtqT, ctx.Preparo or 0.1, ctx.Pesado == true, esc)
	else
		local a = math.clamp(ctx.Andando or 0, 0, 1)
		if ctx.Bloq then
			-- braços cruzados na frente do rosto, agachado
			alvo.OmbroEsq = Vector3.new(rad(100), 0, rad(28))
			alvo.OmbroDir = Vector3.new(rad(95), 0, rad(-28))
			alvo.CotoveloEsq = Vector3.new(rad(115), 0, 0)
			alvo.CotoveloDir = Vector3.new(rad(115), 0, 0)
			alvo.Cintura = Vector3.new(rad(12), 0, 0)
			alvo.Pescoco = Vector3.new(rad(12), 0, 0)
			alvo.QuadrilEsq = Vector3.new(rad(30), 0, rad(-10))
			alvo.QuadrilDir = Vector3.new(rad(20), 0, rad(10))
			alvo.JoelhoEsq = Vector3.new(rad(-45), 0, 0)
			alvo.JoelhoDir = Vector3.new(rad(-40), 0, 0)
			desloc = Vector3.new(0, -0.45 * esc, 0)
			rapidez = 30
		end
		if a > 0.05 then
			-- ciclo de passada
			local f = t * 10
			local s = sin(f)
			alvo.QuadrilEsq += Vector3.new(rad(38 * s * a), 0, 0)
			alvo.QuadrilDir += Vector3.new(rad(-38 * s * a), 0, 0)
			alvo.JoelhoEsq += Vector3.new(rad(-55 * math.max(0, -s) * a), 0, 0)
			alvo.JoelhoDir += Vector3.new(rad(-55 * math.max(0, s) * a), 0, 0)
			alvo.OmbroEsq += Vector3.new(rad(-22 * s * a), 0, 0)
			alvo.OmbroDir += Vector3.new(rad(22 * s * a), 0, 0)
			alvo.Cintura += Vector3.new(rad(8 * a), rad(8 * s * a), 0)
			desloc += Vector3.new(0, abs(sin(f)) * 0.3 * esc * a, 0)
			-- capenga (peças velhas do kit): manca de uma perna, o corpo balança de lado
			local manca = ctx.Manca or 0
			if manca > 0 then
				alvo.QuadrilDir -= Vector3.new(rad(-38 * s * a * 0.45 * manca), 0, 0)
				alvo.JoelhoDir -= Vector3.new(rad(-55 * math.max(0, s) * a * 0.5 * manca), 0, 0)
				alvo.Cintura += Vector3.new(0, 0, rad(7 * s * a * manca))
				desloc += Vector3.new(0, -abs(sin(f)) * 0.12 * esc * a * manca, 0)
			end
			rapidez = 20
		else
			desloc += Vector3.new(0, sin(t * 2.2) * 0.05 * esc - 0.12 * esc, 0)
		end
		-- floreio de habilidade de suporte (escudo / sobrecarga / reparo): "carregando poder"
		if ctx.Floreio and ctx.Floreio < 0.6 then
			local k = sin(math.clamp(ctx.Floreio / 0.6, 0, 1) * math.pi)
			alvo.OmbroEsq = alvo.OmbroEsq:Lerp(Vector3.new(rad(60), 0, rad(-70)), k)
			alvo.OmbroDir = alvo.OmbroDir:Lerp(Vector3.new(rad(60), 0, rad(70)), k)
			alvo.CotoveloEsq = alvo.CotoveloEsq:Lerp(Vector3.new(rad(70), 0, 0), k)
			alvo.CotoveloDir = alvo.CotoveloDir:Lerp(Vector3.new(rad(70), 0, 0), k)
			alvo.Pescoco = alvo.Pescoco:Lerp(Vector3.new(rad(-25), 0, 0), k)
			desloc += Vector3.new(0, -0.5 * esc * k, 0)
		end
	end

	-- companheiro olhando para o dono (giro extra do pescoço, em radianos)
	if ctx.Cabeca then
		alvo.Pescoco += Vector3.new(0, ctx.Cabeca, 0)
	end

	-- desvio de cabeça (Q/E): tronco e cabeça saem para o lado, rápido
	if e == "Desviando" and ctx.DesvioT then
		local L = ctx.DesvioLado or 1
		local k = curva(ctx.DesvioT, 0, 0.06) * (1 - curva(ctx.DesvioT, 0.22, 0.34))
		alvo.Cintura += v3(8 * k, 0, -L * 28 * k)
		alvo.Pescoco += v3(0, 0, -L * 16 * k)
		alvo.JoelhoEsq += v3(-22 * k, 0, 0)
		alvo.JoelhoDir += v3(-22 * k, 0, 0)
		desloc += Vector3.new(L * 0.75 * k * esc, -0.35 * k * esc, 0)
		rapidez = math.max(rapidez, 40)
	end

	-- pulo: parábola, pernas encolhidas no alto e agachadinha ao pousar
	if ctx.PuloT and ctx.PuloT < 0.75 then
		local q = ctx.PuloT / 0.6
		if q < 1 then
			local s = sin(q * math.pi)
			desloc += Vector3.new(0, 4 * q * (1 - q) * 2.6 * esc, 0)
			alvo.QuadrilEsq += v3(50 * s, 0, 0)
			alvo.QuadrilDir += v3(35 * s, 0, 0)
			alvo.JoelhoEsq += v3(-80 * s, 0, 0)
			alvo.JoelhoDir += v3(-70 * s, 0, 0)
			if not golpeAtivo then
				alvo.OmbroEsq += v3(15 * s, 0, -15 * s)
				alvo.OmbroDir += v3(15 * s, 0, 15 * s)
			end
		else
			local pouso = 1 - curva(ctx.PuloT, 0.6, 0.75)
			desloc += Vector3.new(0, -0.45 * pouso * esc, 0)
			alvo.JoelhoEsq += v3(-30 * pouso, 0, 0)
			alvo.JoelhoDir += v3(-30 * pouso, 0, 0)
		end
		rapidez = math.max(rapidez, 30)
	end

	-- recuo ao apanhar (mola que decai)
	self.Recuo = math.max(0, self.Recuo - dt * 5)
	if self.Recuo > 0 then
		local r = self.Recuo
		local tipo = self.RecuoTipo
		if tipo == "Alto" then
			-- cabeça vai para trás (soco/corte no rosto), com um tranco para o lado
			alvo.Pescoco += Vector3.new(rad(-30 * r), rad(self.RecuoLado * 18 * r), 0)
			alvo.Cintura += Vector3.new(rad(-14 * r), rad(self.RecuoLado * 10 * r), 0)
		elseif tipo == "Baixo" then
			-- chute: as pernas cedem
			alvo.JoelhoEsq += Vector3.new(rad(-35 * r), 0, 0)
			alvo.JoelhoDir += Vector3.new(rad(-25 * r), 0, 0)
			alvo.Cintura += Vector3.new(rad(15 * r), 0, 0)
			desloc += Vector3.new(0, -0.4 * r * esc, 0)
		else
			-- no meio (estocada / pesado): dobra para frente
			alvo.Cintura += Vector3.new(rad(28 * r), 0, 0)
			alvo.Pescoco += Vector3.new(rad(10 * r), 0, 0)
		end
		desloc += Vector3.new(0, 0, 0.6 * r * esc)
	end

	-- suaviza
	local k = 1 - math.exp(-rapidez * dt)
	for _, j in JUNTAS do
		self.Ang[j] = self.Ang[j]:Lerp(alvo[j], k)
	end
	self.Desloc = self.Desloc:Lerp(desloc, k)

	-- monta a hierarquia
	local A, P = self.Ang, self.Pivo
	local function gira(pivo: Vector3, a: Vector3): CFrame
		return CFrame.new(pivo) * CFrame.Angles(a.X, a.Y, a.Z) * CFrame.new(-pivo)
	end
	local pelvis = CFrame.new(self.Desloc)
	local tronco = pelvis * gira(P.Cintura, A.Cintura)
	local m: { [string]: CFrame } = {
		Pelvis = pelvis,
		Tronco = tronco,
		Cabeca = tronco * gira(P.Pescoco, A.Pescoco),
	}
	for _, s in { "Esq", "Dir" } do
		local braco = tronco * gira(P["Ombro" .. s], A["Ombro" .. s])
		m["Braco" .. s] = braco
		m["Antebraco" .. s] = braco * gira(P["Cotovelo" .. s], A["Cotovelo" .. s])
		local coxa = pelvis * gira(P["Quadril" .. s], A["Quadril" .. s])
		m["Coxa" .. s] = coxa
		m["Canela" .. s] = coxa * gira(P["Joelho" .. s], A["Joelho" .. s])
	end
	local cfs = table.create(#self.Pecas)
	for i, _ in self.Pecas do
		cfs[i] = base * (m[self.Grupo[i]] or pelvis) * self.Repouso[i]
	end
	workspace:BulkMoveTo(self.Pecas, cfs, Enum.BulkMoveMode.FireCFrameChanged)
end

-- tipo: "Alto" (rosto), "Baixo" (pernas) ou "Meio" (barriga)
function RoboAnimado:apanhar(forca: number, tipo: string?)
	self.Recuo = math.min(1.6, self.Recuo + forca)
	self.RecuoTipo = tipo or "Meio"
	self.RecuoLado = math.random() < 0.5 and -1 or 1
end

return RoboAnimado
