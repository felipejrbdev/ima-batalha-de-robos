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

-- ctx: Estado, Desde (s no estado), Combo, Andando (0..1), Bloq, Hab, Floreio (s desde), Fim ("Vitoria"/"Derrota"/nil)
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
	elseif e == "Livre" then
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
			rapidez = 24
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
	elseif e == "Atacando" then
		rapidez = 34
		local combo = ctx.Combo or 1
		if combo == 3 then
			-- finalizador: braços sobem e descem esmagando
			local sobe = curva(p, 0, 0.16)
			local desce = curva(p, 0.16, 0.26)
			local braco = rad(165 * sobe - 120 * desce)
			alvo.OmbroEsq = Vector3.new(braco, 0, rad(-10))
			alvo.OmbroDir = Vector3.new(braco, 0, rad(10))
			alvo.CotoveloEsq = Vector3.new(rad(40 - 30 * desce), 0, 0)
			alvo.CotoveloDir = Vector3.new(rad(40 - 30 * desce), 0, 0)
			alvo.Cintura = Vector3.new(rad(-12 * sobe + 38 * desce), 0, 0)
			alvo.Pescoco = Vector3.new(rad(-10 * sobe + 10 * desce), 0, 0)
			alvo.QuadrilEsq = Vector3.new(rad(35 * desce), 0, rad(-12))
			alvo.QuadrilDir = Vector3.new(rad(-20 * desce), 0, rad(12))
			alvo.JoelhoEsq = Vector3.new(rad(-45 * desce), 0, 0)
			alvo.JoelhoDir = Vector3.new(rad(-35 * desce), 0, 0)
			desloc = Vector3.new(0, (0.3 * sobe - 0.8 * desce) * esc, -0.8 * desce * esc)
		else
			-- soco: 1 = direito, 2 = esquerdo. Puxa e estica.
			local prep = curva(p, 0, 0.08)
			local soco = curva(p, 0.08, 0.16)
			local s = combo == 1 and "Dir" or "Esq"
			local o = combo == 1 and "Esq" or "Dir"
			local sinal = combo == 1 and 1 or -1
			alvo["Ombro" .. s] = Vector3.new(rad(40 + 50 * soco - 10 * prep), 0, rad(sinal * (12 - 18 * soco)))
			alvo["Cotovelo" .. s] = Vector3.new(rad(100 + 20 * prep - 115 * soco), 0, 0)
			alvo["Ombro" .. o] = Vector3.new(rad(45), 0, rad(-sinal * 18))
			alvo["Cotovelo" .. o] = Vector3.new(rad(110), 0, 0)
			alvo.Cintura = Vector3.new(rad(10 * soco), rad(sinal * (-15 * prep + 40 * soco)), 0)
			alvo.QuadrilEsq = Vector3.new(rad(sinal * 20 * soco + 10), 0, rad(-6))
			alvo.QuadrilDir = Vector3.new(rad(-sinal * 20 * soco - 5), 0, rad(6))
			alvo.JoelhoEsq = Vector3.new(rad(-25), 0, 0)
			alvo.JoelhoDir = Vector3.new(rad(-20), 0, 0)
			desloc = Vector3.new(0, -0.2 * esc, -0.9 * soco * esc)
		end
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
	elseif e == "Esquivando" then
		rapidez = 30
		alvo.Cintura = Vector3.new(rad(-18), rad(25), rad(15))
		alvo.OmbroEsq = Vector3.new(rad(20), 0, rad(-60))
		alvo.OmbroDir = Vector3.new(rad(20), 0, rad(60))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(40), 0, 0), Vector3.new(rad(40), 0, 0)
		alvo.QuadrilEsq = Vector3.new(rad(50), 0, rad(-20))
		alvo.QuadrilDir = Vector3.new(rad(-30), 0, rad(20))
		alvo.JoelhoEsq = Vector3.new(rad(-70), 0, 0)
		alvo.JoelhoDir = Vector3.new(rad(-50), 0, 0)
		desloc = Vector3.new(0, -0.8 * esc, 0)
	elseif e == "Atordoado" then
		rapidez = 22
		local w = sin(t * 26)
		alvo.Pescoco = Vector3.new(rad(-30), 0, rad(12 * w))
		alvo.Cintura = Vector3.new(rad(-18), rad(10 * w), rad(6 * w))
		alvo.OmbroEsq = Vector3.new(rad(-10), 0, rad(-55 - 10 * w))
		alvo.OmbroDir = Vector3.new(rad(-10), 0, rad(55 + 10 * w))
		alvo.CotoveloEsq, alvo.CotoveloDir = Vector3.new(rad(20), 0, 0), Vector3.new(rad(20), 0, 0)
		alvo.JoelhoEsq = Vector3.new(rad(-25), 0, 0)
		alvo.JoelhoDir = Vector3.new(rad(-10), 0, 0)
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
	end

	-- recuo ao apanhar (mola que decai)
	self.Recuo = math.max(0, self.Recuo - dt * 4)
	if self.Recuo > 0 then
		local r = self.Recuo
		alvo.Cintura += Vector3.new(rad(-22 * r), 0, 0)
		alvo.Pescoco += Vector3.new(rad(-18 * r), 0, 0)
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

function RoboAnimado:apanhar(forca: number)
	self.Recuo = math.min(1.6, self.Recuo + forca)
end

return RoboAnimado
