--!strict
-- Combate em TEMPO REAL (decisão do criador em 18/11/2026, substitui os turnos do GDD 8).
-- Simulação pura (sem Roblox), rodada no servidor a 30 Hz. A mesma serve para PvE e PvP.
-- Plano 2D (x, z) sobre a plataforma; o cliente só desenha o que o servidor manda.
-- Valores marcados [hipótese] são ponto de partida de balanceamento.

local Pecas = require(script.Parent.Pecas)

local Combate = {}

Combate.DURACAO = 90 -- segundos
Combate.LIMITE = 31 -- meia-largura da plataforma (passou disso, caiu)
Combate.ENERGIA_MAX_BASE = 5
Combate.ENERGIA_MAX_LIMITE = 8
Combate.ENERGIA_POR_SEGUNDO = 1 / 3 -- [hipótese]
Combate.ENERGIA_POR_ACERTO = 0.5 -- [hipótese]
Combate.DISTANCIA_MINIMA = 5.6 -- robôs não se atravessam

-- atributos-base do chassi, somados às peças [hipótese]
Combate.BASE = { Vida = 120, Ataque = 10, Defesa = 5, Velocidade = 10, Energia = 0 }

-- golpes do combo leve (o 3º quebra a defesa e arremessa) [hipótese]
Combate.COMBO = {
	{ Coef = 0.3, Empurrao = 12, Alcance = 7, Preparo = 0.12, Recarga = 0.35 },
	{ Coef = 0.3, Empurrao = 14, Alcance = 7, Preparo = 0.12, Recarga = 0.3 },
	{ Coef = 0.55, Empurrao = 62, Alcance = 7.5, Preparo = 0.2, Recarga = 0.8, Quebra = true },
}
Combate.JANELA_COMBO = 0.7
Combate.ESQUIVA = { Duracao = 0.22, Velocidade = 46, Recarga = 1.1 }
Combate.ATORDOADO = 0.25
Combate.QUEBRA_GUARDA = 0.7

-- habilidades (o núcleo define a do robô; sem núcleos ainda, o jogador usa GolpePesado) [hipótese]
Combate.Habilidades = {
	GolpePesado = { Nome = "Golpe Pesado", Custo = 3 }, -- avanço + golpe forte que quebra defesa
	PulsoEletrico = { Nome = "Pulso Elétrico", Custo = 3 }, -- disparo à distância, deixa lento
	EscudoMagnetico = { Nome = "Escudo Magnético", Custo = 3 }, -- 4 s de -70% de dano
	Sobrecarga = { Nome = "Sobrecarga", Custo = 2 }, -- próximos 3 golpes +50%
	Reparacao = { Nome = "Reparação", Custo = 4 }, -- cura 15%
}
Combate.HABILIDADE_PADRAO = "GolpePesado"

type V2 = Vector2

export type Lutador = {
	Nome: string,
	Pecas: { [string]: string },
	VidaMax: number,
	Vida: number,
	Ataque: number,
	Defesa: number,
	Velocidade: number,
	EnergiaMax: number,
	Energia: number,
	Habilidade: string,
	Peso: number,
	AlcanceExtra: number,
	Pos: V2,
	Vel: V2, -- empurrão (pode jogar para fora)
	VelPropria: V2, -- esquiva / avanço (para na beirada)
	Olhar: V2,
	Estado: string, -- Livre | Atacando | Habilidade | Esquivando | Atordoado | Caindo
	Timer: number,
	Golpe: any?,
	Combo: number,
	JanelaCombo: number,
	CdAtaque: number,
	CdEsquiva: number,
	Bloqueando: boolean,
	EscudoT: number,
	SobrecargaN: number,
	LentoT: number,
	Andando: number, -- 0..1 para animação
}

export type Entrada = { Mov: V2, Bloq: boolean, Acoes: { string } }

export type Sim = {
	A: Lutador,
	B: Lutador,
	T: number,
	Eventos: { any },
	Fim: string?, -- "A" | "B" | "Empate"
	Ordem: boolean?,
	Motivo: string?,
}

function Combate.novoLutador(nome: string, pecas: { [string]: string }, habilidade: string?, multiplicador: number?): Lutador
	local ids = {}
	for _, id in pecas do
		table.insert(ids, id)
	end
	local t = Pecas.somar(ids)
	local m = multiplicador or 1
	local alcanceExtra = 0
	for _, id in ids do
		local p = Pecas.obter(id)
		alcanceExtra += p and p.Alcance or 0
	end
	local vidaMax = math.max(20, math.floor((Combate.BASE.Vida + (t.Vida or 0)) * m))
	return {
		Nome = nome,
		Pecas = pecas,
		VidaMax = vidaMax,
		Vida = vidaMax,
		Ataque = math.max(1, math.floor((Combate.BASE.Ataque + (t.Ataque or 0)) * m)),
		Defesa = math.max(0, math.floor((Combate.BASE.Defesa + (t.Defesa or 0)) * m)),
		Velocidade = math.max(1, Combate.BASE.Velocidade + (t.Velocidade or 0)),
		EnergiaMax = math.clamp(Combate.ENERGIA_MAX_BASE + (t.Energia or 0), 1, Combate.ENERGIA_MAX_LIMITE),
		Energia = 0,
		Habilidade = habilidade or Combate.HABILIDADE_PADRAO,
		-- mais vida = mais pesado = voa menos ao apanhar
		Peso = math.clamp(vidaMax / 145, 0.65, 1.5),
		AlcanceExtra = alcanceExtra,
		Pos = Vector2.zero,
		Vel = Vector2.zero,
		VelPropria = Vector2.zero,
		Olhar = Vector2.new(1, 0),
		Estado = "Livre",
		Timer = 0,
		Golpe = nil,
		Combo = 0,
		JanelaCombo = 0,
		CdAtaque = 0,
		CdEsquiva = 0,
		Bloqueando = false,
		EscudoT = 0,
		SobrecargaN = 0,
		LentoT = 0,
		Andando = 0,
	}
end

function Combate.novaSim(a: Lutador, b: Lutador): Sim
	a.Pos, b.Pos = Vector2.new(-14, 0), Vector2.new(14, 0)
	return { A = a, B = b, T = Combate.DURACAO, Eventos = {}, Fim = nil, Motivo = nil }
end

local function velocidadeMov(f: Lutador): number
	local v = 9 + f.Velocidade * 0.45 -- [hipótese] studs/s
	if f.Bloqueando then
		v *= 0.45
	end
	if f.LentoT > 0 then
		v *= 0.7
	end
	return v
end

-- GDD 8.6: DanoFinal = max(1, floor(DanoBase * 100 / (100 + DefesaEfetiva)))
local function calcDano(at: Lutador, alvo: Lutador, coef: number): number
	local base = at.Ataque * coef
	if at.SobrecargaN > 0 then
		base *= 1.5
		at.SobrecargaN -= 1
	end
	return math.max(1, math.floor(base * 100 / (100 + alvo.Defesa)))
end

local function nome(sim: Sim, f: Lutador): string
	return f == sim.A and "A" or "B"
end

-- aplica um golpe de "at" em "alvo" se estiver no alcance/na frente
local function acertar(sim: Sim, at: Lutador, alvo: Lutador, g: any)
	if alvo.Estado == "Caindo" or alvo.Estado == "Esquivando" then
		return
	end
	local delta = alvo.Pos - at.Pos
	local dist = delta.Magnitude
	if dist > g.Alcance + (at.AlcanceExtra or 0) then
		return
	end
	local dir = dist > 0.01 and delta.Unit or at.Olhar
	if dir:Dot(at.Olhar) < (g.Cone or 0.3) then
		return
	end
	local dano = calcDano(at, alvo, g.Coef)
	local empurrao = g.Empurrao / alvo.Peso
	local ev = { T = "Golpe", De = nome(sim, at), Dano = 0, Combo = g.N, Hab = g.Hab }
	-- bloqueio só vale de frente
	local deFrente = alvo.Olhar:Dot(-dir) > 0.2
	if alvo.Bloqueando and deFrente then
		if g.Quebra then
			alvo.Bloqueando = false
			alvo.Estado, alvo.Timer = "Atordoado", Combate.QUEBRA_GUARDA
			dano = math.max(1, math.floor(dano * 0.5))
			ev.Quebra = true
		else
			dano = math.max(1, math.floor(dano * 0.3))
			empurrao *= 0.35
			ev.Bloqueio = true
		end
	else
		if alvo.Estado ~= "Habilidade" or not g.Leve then
			alvo.Estado, alvo.Timer = "Atordoado", Combate.ATORDOADO
			alvo.Golpe = nil
		end
	end
	if alvo.EscudoT > 0 then
		dano = math.max(1, math.floor(dano * 0.3))
		ev.Escudo = true
	end
	alvo.Vida = math.max(0, alvo.Vida - dano)
	alvo.Vel += dir * empurrao
	at.Energia = math.min(at.EnergiaMax, at.Energia + Combate.ENERGIA_POR_ACERTO)
	if g.Lento then
		alvo.LentoT = 3
	end
	ev.Dano = dano
	table.insert(sim.Eventos, ev)
end

local function iniciarAcao(sim: Sim, f: Lutador, o: Lutador, acao: string, mov: V2)
	local livre = f.Estado == "Livre"
	if acao == "Atacar" then
		if not livre or f.CdAtaque > 0 or f.Bloqueando then
			return
		end
		f.Combo = f.JanelaCombo > 0 and (f.Combo % #Combate.COMBO) + 1 or 1
		local g = table.clone(Combate.COMBO[f.Combo])
		g.N, g.Leve = f.Combo, f.Combo < 3
		f.Golpe = g
		f.Estado, f.Timer = "Atacando", g.Preparo
		f.CdAtaque = g.Recarga
		f.JanelaCombo = Combate.JANELA_COMBO + g.Preparo
		table.insert(sim.Eventos, { T = "Ataque", De = nome(sim, f), Combo = f.Combo })
	elseif acao == "Esquivar" then
		if not (livre or f.Estado == "Atacando") or f.CdEsquiva > 0 then
			return
		end
		local dir = mov.Magnitude > 0.1 and mov.Unit or -f.Olhar
		f.Estado, f.Timer = "Esquivando", Combate.ESQUIVA.Duracao
		f.Bloqueando = false
		f.VelPropria = dir * Combate.ESQUIVA.Velocidade
		f.CdEsquiva = Combate.ESQUIVA.Recarga
		f.Golpe = nil
		table.insert(sim.Eventos, { T = "Esquiva", De = nome(sim, f) })
	elseif acao == "Habilidade" then
		local h = Combate.Habilidades[f.Habilidade]
		if not livre or not h or f.Energia < h.Custo then
			return
		end
		f.Energia -= h.Custo
		f.Bloqueando = false
		local id = f.Habilidade
		table.insert(sim.Eventos, { T = "Habilidade", De = nome(sim, f), Id = id })
		if id == "GolpePesado" then
			f.Estado, f.Timer = "Habilidade", 0.28
			f.VelPropria = f.Olhar * 34 -- avanço
			f.Golpe = { Coef = 0.9, Empurrao = 85, Alcance = 8, Quebra = true, Hab = id }
		elseif id == "PulsoEletrico" then
			f.Estado, f.Timer = "Habilidade", 0.25
			f.Golpe = { Coef = 0.5, Empurrao = 30, Alcance = 20, Cone = 0.75, Lento = true, Hab = id }
		elseif id == "EscudoMagnetico" then
			f.EscudoT = 4
		elseif id == "Sobrecarga" then
			f.SobrecargaN = 3
		elseif id == "Reparacao" then
			local cura = math.floor(f.VidaMax * 0.15)
			f.Vida = math.min(f.VidaMax, f.Vida + cura)
			table.insert(sim.Eventos, { T = "Cura", De = nome(sim, f), Valor = cura })
		end
	end
end

local function passoLutador(sim: Sim, f: Lutador, o: Lutador, ent: Entrada, dt: number)
	if f.Estado == "Caindo" then
		f.Timer -= dt
		return
	end
	-- recargas e efeitos
	f.CdAtaque = math.max(0, f.CdAtaque - dt)
	f.CdEsquiva = math.max(0, f.CdEsquiva - dt)
	f.JanelaCombo = math.max(0, f.JanelaCombo - dt)
	f.EscudoT = math.max(0, f.EscudoT - dt)
	f.LentoT = math.max(0, f.LentoT - dt)
	f.Energia = math.min(f.EnergiaMax, f.Energia + Combate.ENERGIA_POR_SEGUNDO * dt)
	-- sempre de frente para o adversário
	local d = o.Pos - f.Pos
	if d.Magnitude > 0.01 then
		f.Olhar = d.Unit
	end
	local mov = ent.Mov
	if mov.Magnitude > 1 then
		mov = mov.Unit
	end
	f.Bloqueando = ent.Bloq and (f.Estado == "Livre") or false
	for _, a in ent.Acoes do
		iniciarAcao(sim, f, o, a, mov)
	end
	-- estados com tempo
	if f.Estado ~= "Livre" then
		f.Timer -= dt
		if f.Timer <= 0 then
			if (f.Estado == "Atacando" or f.Estado == "Habilidade") and f.Golpe then
				acertar(sim, f, o, f.Golpe)
			end
			f.Golpe = nil
			f.Estado = "Livre"
		end
	end
	-- movimento
	local andar = Vector2.zero
	if f.Estado == "Livre" then
		andar = mov * velocidadeMov(f)
	elseif f.Estado == "Atacando" then
		andar = f.Olhar * 4 -- passinho para frente no golpe
	end
	f.Andando = andar.Magnitude
	-- andando, o robô para na beirada; só empurrão (golpe/esquiva) joga para fora
	local borda = Combate.LIMITE - 0.8
	local p = f.Pos + (andar + f.VelPropria) * dt
	p = Vector2.new(math.clamp(p.X, -math.max(borda, math.abs(f.Pos.X)), math.max(borda, math.abs(f.Pos.X))), math.clamp(p.Y, -math.max(borda, math.abs(f.Pos.Y)), math.max(borda, math.abs(f.Pos.Y))))
	f.Pos = p + f.Vel * dt
	f.Vel *= math.exp(-7 * dt)
	f.VelPropria *= math.exp(-(f.Estado == "Esquivando" and 2 or 9) * dt)
	-- caiu da plataforma
	if math.abs(f.Pos.X) > Combate.LIMITE or math.abs(f.Pos.Y) > Combate.LIMITE then
		f.Estado, f.Timer = "Caindo", 1.5
		f.Vida = 0
		table.insert(sim.Eventos, { T = "Fora", De = nome(sim, f) })
	end
end

function Combate.passo(sim: Sim, dt: number, entA: Entrada, entB: Entrada)
	if sim.Fim then
		return
	end
	sim.T = math.max(0, sim.T - dt)
	sim.Ordem = not sim.Ordem
	if sim.Ordem then
		passoLutador(sim, sim.A, sim.B, entA, dt)
		passoLutador(sim, sim.B, sim.A, entB, dt)
	else
		passoLutador(sim, sim.B, sim.A, entB, dt)
		passoLutador(sim, sim.A, sim.B, entA, dt)
	end
	-- não se atravessam
	local a, b = sim.A, sim.B
	if a.Estado ~= "Caindo" and b.Estado ~= "Caindo" then
		local d = b.Pos - a.Pos
		local dist = d.Magnitude
		if dist < Combate.DISTANCIA_MINIMA then
			local n = dist > 0.01 and d.Unit or Vector2.new(1, 0)
			local sobra = (Combate.DISTANCIA_MINIMA - dist) / 2
			-- empurrar andando não derruba ninguém: a separação respeita a beirada
			local function mover(f: Lutador, d: Vector2)
				local borda = Combate.LIMITE - 0.8
				local p = f.Pos + d
				local mx, mz = math.max(borda, math.abs(f.Pos.X)), math.max(borda, math.abs(f.Pos.Y))
				f.Pos = Vector2.new(math.clamp(p.X, -mx, mx), math.clamp(p.Y, -mz, mz))
			end
			mover(a, -n * sobra)
			mover(b, n * sobra)
		end
	end
	-- fim
	local aCaiu, bCaiu = a.Vida <= 0, b.Vida <= 0
	if aCaiu or bCaiu then
		sim.Fim = (aCaiu and bCaiu) and "Empate" or (aCaiu and "B" or "A")
		sim.Motivo = (a.Estado == "Caindo" or b.Estado == "Caindo") and "Fora" or "Nocaute"
	elseif sim.T <= 0 then
		local pa, pb = a.Vida / a.VidaMax, b.Vida / b.VidaMax
		sim.Fim = math.abs(pa - pb) < 1e-6 and "Empate" or (pa > pb and "A" or "B")
		sim.Motivo = "Tempo"
	end
end

-- IA do PvE (GDD 8.9 adaptado ao tempo real). "nivel" 0..1: reação, agressividade e defesa.
function Combate.decidirIA(sim: Sim, eu: Lutador, outro: Lutador, nivel: number, rng: Random, memoria: any): Entrada
	local ent: Entrada = { Mov = Vector2.zero, Bloq = false, Acoes = {} }
	if eu.Estado == "Caindo" then
		return ent
	end
	local d = outro.Pos - eu.Pos
	local dist = d.Magnitude
	local dir = dist > 0.01 and d.Unit or Vector2.new(1, 0)
	local perp = Vector2.new(-dir.Y, dir.X)
	-- longe da borda: se estiver perto, volta para o centro
	local perigo = math.max(math.abs(eu.Pos.X), math.abs(eu.Pos.Y)) > Combate.LIMITE - 7
	if perigo then
		ent.Mov = (-eu.Pos).Unit
	elseif dist > 6 then
		-- aproxima, tentando ficar entre o adversário e o centro (para empurrá-lo para fora)
		local alvo = outro.Pos - (outro.Pos.Magnitude > 0.1 and outro.Pos.Unit or Vector2.new(1, 0)) * 5
		local v = alvo - eu.Pos
		ent.Mov = v.Magnitude > 0.1 and v.Unit or dir
		ent.Mov += perp * math.sin(os.clock() * 1.3 + (memoria.Fase or 0)) * 0.35
	else
		-- perto: rodeia um pouco
		ent.Mov = perp * (memoria.Lado or 1) * 0.4
	end
	-- reage ao ataque do outro (bloqueia ou esquiva)
	local ameacado = (outro.Estado == "Atacando" or outro.Estado == "Habilidade") and dist < 10
	if ameacado then
		if memoria.Reacao == nil then
			memoria.Reacao = rng:NextNumber() < nivel and (rng:NextNumber() < 0.7 and "Bloq" or "Esq") or "Nada"
		end
		if memoria.Reacao == "Bloq" then
			ent.Bloq = true
		elseif memoria.Reacao == "Esq" then
			table.insert(ent.Acoes, "Esquivar")
			memoria.Reacao = "Nada"
		end
	else
		memoria.Reacao = nil
	end
	-- ataque
	local h = Combate.Habilidades[eu.Habilidade]
	if not ent.Bloq and eu.Estado == "Livre" then
		if h and eu.Energia >= h.Custo and rng:NextNumber() < 0.04 + nivel * 0.06 then
			local ofensiva = eu.Habilidade == "GolpePesado" or eu.Habilidade == "PulsoEletrico"
			local util = (eu.Habilidade == "Reparacao" and eu.Vida < eu.VidaMax * 0.6)
				or (eu.Habilidade == "EscudoMagnetico" and dist < 9)
				or (eu.Habilidade == "Sobrecarga" and dist < 9)
			if (ofensiva and dist < (eu.Habilidade == "PulsoEletrico" and 18 or 9)) or util then
				table.insert(ent.Acoes, "Habilidade")
			end
		end
		if dist < 7 and eu.CdAtaque <= 0 and rng:NextNumber() < 0.25 + nivel * 0.55 then
			table.insert(ent.Acoes, "Atacar")
		end
	end
	if rng:NextNumber() < 0.01 then
		memoria.Lado = -(memoria.Lado or 1)
	end
	return ent
end

-- estado de um lutador para o cliente
function Combate.publico(f: Lutador): { [string]: any }
	local h = Combate.Habilidades[f.Habilidade]
	return {
		Nome = f.Nome,
		Pecas = f.Pecas,
		X = f.Pos.X,
		Z = f.Pos.Y,
		OX = f.Olhar.X,
		OZ = f.Olhar.Y,
		Vida = f.Vida,
		VidaMax = f.VidaMax,
		Energia = f.Energia,
		EnergiaMax = f.EnergiaMax,
		Estado = f.Estado,
		Bloq = f.Bloqueando,
		Escudo = f.EscudoT > 0,
		Sobrecarga = f.SobrecargaN > 0,
		Lento = f.LentoT > 0,
		CdAtaque = f.CdAtaque,
		CdEsquiva = f.CdEsquiva,
		Combo = f.Combo,
		Andando = f.Andando,
		Habilidade = f.Habilidade,
		HabilidadeNome = h and h.Nome or "",
		HabilidadeCusto = h and h.Custo or 0,
	}
end

return Combate
