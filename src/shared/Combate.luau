--!strict
-- Combate em TEMPO REAL — LUTA 2.0 (pedido do criador em 18/11/2026; a 1.0 está em backups/luta_1.0).
-- Simulação pura (sem Roblox), rodada no servidor a 30 Hz. A mesma serve para PvE e PvP.
-- Plano 2D (x, z) sobre a plataforma; o cliente só desenha o que o servidor manda.
--
-- Golpes (ações vindas do cliente):
--   "M1" botão esquerdo  -> soco esquerdo   | com espada: corte diagonal (alterna lados; o 5º no ritmo = estocada)
--   "M2" botão direito   -> soco direito    | com espada: soco esquerdo (mão livre)
--   "P1"/"P2" Shift + botão esq./dir. -> chute esquerdo / direito (golpe BAIXO)
--   sufixo "*" (segurando R) -> versão PESADA: mais lenta, muito mais forte, quebra a defesa
--   "DesvioEsq"/"DesvioDir" (Q/E) -> tira a cabeça: golpes ALTOS (socos/cortes) erram
--   "Pular" (Espaço) -> no ar, golpes BAIXOS (chutes) erram
--   { Nome = "Esquivar", Dir = Vector2 } (Shift, Shift + direção) -> arrancada para o lado
--   Bloq contínuo (os dois botões juntos) -> -70% de dano de frente; pesados quebram a guarda
--   "Habilidade" (F) -> habilidade do núcleo (energia)
-- Valores marcados [hipótese] são ponto de partida de balanceamento.

local Pecas = require(script.Parent.Pecas)

local Combate = {}

Combate.DURACAO = 90 -- segundos
Combate.LIMITE = 31 -- meia-largura da plataforma (passou disso, caiu)
Combate.ENERGIA_MAX_BASE = 5
Combate.ENERGIA_MAX_LIMITE = 8
Combate.ENERGIA_POR_SEGUNDO = 1 / 3 -- [hipótese]
Combate.ENERGIA_POR_ACERTO = 0.35 -- [hipótese]
Combate.DISTANCIA_MINIMA = 5.6 -- robôs não se atravessam

-- atributos-base do chassi, somados às peças [hipótese]
Combate.BASE = { Vida = 120, Ataque = 10, Defesa = 5, Velocidade = 10, Energia = 0 }

-- golpes [hipótese]. Preparo = tempo até o impacto; Recarga = até poder golpear de novo; Atordoa = tempo que o alvo trava.
-- Altura: "Alto" (desvio de cabeça escapa), "Baixo" (pulo escapa), "Meio" (só bloqueio/esquiva)
Combate.GOLPES = {
	SocoEsq = { Coef = 0.2, Empurrao = 3, Alcance = 6.6, Preparo = 0.07, Recarga = 0.2, Atordoa = 0.12, Altura = "Alto" },
	SocoDir = { Coef = 0.22, Empurrao = 3.5, Alcance = 6.6, Preparo = 0.07, Recarga = 0.2, Atordoa = 0.12, Altura = "Alto" },
	ChuteEsq = { Coef = 0.36, Empurrao = 11, Alcance = 7.4, Preparo = 0.14, Recarga = 0.42, Atordoa = 0.26, Altura = "Baixo" },
	ChuteDir = { Coef = 0.38, Empurrao = 12, Alcance = 7.4, Preparo = 0.14, Recarga = 0.42, Atordoa = 0.26, Altura = "Baixo" },
	Corte1 = { Coef = 0.3, Empurrao = 5, Alcance = 7, Preparo = 0.09, Recarga = 0.24, Atordoa = 0.16, Altura = "Alto" },
	Corte2 = { Coef = 0.3, Empurrao = 5, Alcance = 7, Preparo = 0.09, Recarga = 0.24, Atordoa = 0.16, Altura = "Alto" },
	Estocada = { Coef = 0.75, Empurrao = 36, Alcance = 7.8, Preparo = 0.12, Recarga = 0.5, Atordoa = 0.4, Altura = "Meio", Quebra = true },
}
-- versão pesada (R): multiplica e acrescenta
Combate.PESADO = { Coef = 2.2, Empurrao = 3.4, Preparo = 0.2, Recarga = 0.38, Atordoa = 0.45 }
Combate.CORTES_PARA_ESTOCADA = 4 -- cortes seguidos no ritmo antes da estocada
Combate.JANELA_RITMO = 0.55 -- tempo para o próximo corte manter o ritmo (depois da recarga)
Combate.JANELA_SEQUENCIA = 1.0 -- acertos seguidos dentro disso contam como combo (só visual)

Combate.ESQUIVA = { Duracao = 0.22, Velocidade = 46, Recarga = 0.9 }
Combate.DESVIO = { Duracao = 0.32, Recarga = 0.45 }
Combate.PULO = { Duracao = 0.6, Recarga = 0.2 }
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
	Armado: boolean,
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
	Estado: string, -- Livre | Atacando | Habilidade | Esquivando | Desviando | Atordoado | Caindo
	Timer: number,
	Golpe: any?,
	AtqN: number, -- conta golpes iniciados (o cliente reinicia a animação quando muda)
	UltAtaque: string?, -- último golpe iniciado (a animação continua depois do impacto)
	UltPesado: boolean,
	UltPreparo: number,
	CdAtaque: number,
	CdEsquiva: number,
	CdDesvio: number,
	CdPulo: number,
	Ritmo: number, -- cortes seguidos de espada
	RitmoT: number,
	Sequencia: number, -- acertos seguidos (combo visual)
	SeqT: number,
	DesvioLado: number, -- -1 esquerda, 1 direita
	DesvioN: number,
	ArT: number, -- tempo restante no ar (0 = no chão)
	PuloN: number,
	EsquivaN: number,
	EsquivaDir: V2,
	Bloqueando: boolean,
	EscudoT: number,
	SobrecargaN: number,
	LentoT: number,
	Andando: number, -- velocidade para a animação
}

export type Entrada = { Mov: V2, Bloq: boolean, Acoes: { any } }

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
		Armado = pecas.Arma ~= nil,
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
		AtqN = 0,
		UltAtaque = nil,
		UltPesado = false,
		UltPreparo = 0.1,
		CdAtaque = 0,
		CdEsquiva = 0,
		CdDesvio = 0,
		CdPulo = 0,
		Ritmo = 0,
		RitmoT = 0,
		Sequencia = 0,
		SeqT = 0,
		DesvioLado = 0,
		DesvioN = 0,
		ArT = 0,
		PuloN = 0,
		EsquivaN = 0,
		EsquivaDir = Vector2.zero,
		Bloqueando = false,
		EscudoT = 0,
		SobrecargaN = 0,
		LentoT = 0,
		Andando = 0,
	}
end

function Combate.novaSim(a: Lutador, b: Lutador): Sim
	a.Pos, b.Pos = Vector2.new(-14, 0), Vector2.new(14, 0)
	a.Olhar, b.Olhar = Vector2.new(1, 0), Vector2.new(-1, 0)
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

-- golpe pronto (com os extras do pesado / alcance da arma)
local function montarGolpe(id: string, pesado: boolean): any
	local g = table.clone(Combate.GOLPES[id])
	g.Id = id
	if pesado then
		local P = Combate.PESADO
		g.Coef *= P.Coef
		g.Empurrao *= P.Empurrao
		g.Preparo += P.Preparo
		g.Recarga += P.Recarga
		g.Atordoa = P.Atordoa
		g.Quebra = true
		g.Pesado = true
	end
	return g
end

-- aplica um golpe de "at" em "alvo" se estiver no alcance/na frente
local function acertar(sim: Sim, at: Lutador, alvo: Lutador, g: any)
	if alvo.Estado == "Caindo" or alvo.Estado == "Esquivando" then
		return
	end
	local delta = alvo.Pos - at.Pos
	local dist = delta.Magnitude
	local extra = (g.Id == "Corte1" or g.Id == "Corte2" or g.Id == "Estocada") and at.AlcanceExtra or 0
	if dist > g.Alcance + extra then
		return
	end
	local dir = dist > 0.01 and delta.Unit or at.Olhar
	if dir:Dot(at.Olhar) < (g.Cone or 0.3) then
		return
	end
	-- desvio de cabeça escapa de golpe alto; pulo escapa de golpe baixo
	if g.Altura == "Alto" and alvo.Estado == "Desviando" then
		table.insert(sim.Eventos, { T = "Errou", De = nome(sim, at), Por = "Desvio" })
		return
	end
	if g.Altura == "Baixo" and alvo.ArT > 0 then
		table.insert(sim.Eventos, { T = "Errou", De = nome(sim, at), Por = "Pulo" })
		return
	end
	local dano = calcDano(at, alvo, g.Coef)
	local empurrao = g.Empurrao / alvo.Peso
	local ev = { T = "Golpe", De = nome(sim, at), Dano = 0, Id = g.Id, Pesado = g.Pesado, Hab = g.Hab, Altura = g.Altura }
	-- bloqueio só vale de frente
	local deFrente = alvo.Olhar:Dot(-dir) > 0.2
	if alvo.Bloqueando and deFrente then
		if g.Quebra then
			alvo.Bloqueando = false
			alvo.Estado, alvo.Timer = "Atordoado", Combate.QUEBRA_GUARDA
			alvo.Golpe = nil
			dano = math.max(1, math.floor(dano * 0.5))
			ev.Quebra = true
		else
			dano = math.max(1, math.floor(dano * 0.3))
			empurrao *= 0.35
			ev.Bloqueio = true
		end
	else
		-- quem apanha perde o golpe que estava preparando (exceto habilidade contra golpe leve)
		if alvo.Estado ~= "Habilidade" or g.Pesado or g.Hab then
			alvo.Estado, alvo.Timer = "Atordoado", g.Atordoa or 0.25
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
	-- combo visual: acertos seguidos
	if not ev.Bloqueio then
		at.Sequencia = at.SeqT > 0 and at.Sequencia + 1 or 1
		at.SeqT = Combate.JANELA_SEQUENCIA
		ev.Seq = at.Sequencia
	end
	ev.Dano = dano
	table.insert(sim.Eventos, ev)
end

-- traduz o botão no golpe (depende de estar armado e do ritmo da espada)
local function golpeDoBotao(f: Lutador, botao: string, pesado: boolean): string?
	if botao == "P1" then
		return "ChuteEsq"
	elseif botao == "P2" then
		return "ChuteDir"
	elseif botao == "M2" then
		return f.Armado and "SocoEsq" or "SocoDir"
	elseif botao == "M1" then
		if not f.Armado then
			return "SocoEsq"
		end
		if pesado then
			f.Ritmo = 0
			return "Corte1"
		end
		if f.RitmoT > 0 and f.Ritmo >= Combate.CORTES_PARA_ESTOCADA then
			f.Ritmo = 0
			return "Estocada"
		end
		f.Ritmo = f.RitmoT > 0 and f.Ritmo + 1 or 1
		return f.Ritmo % 2 == 1 and "Corte1" or "Corte2"
	end
	return nil
end

local function iniciarAcao(sim: Sim, f: Lutador, o: Lutador, acao: any, mov: V2)
	local livre = f.Estado == "Livre"
	local nomeAcao = type(acao) == "table" and acao.Nome or acao
	if type(nomeAcao) ~= "string" then
		return
	end
	local pesado = string.sub(nomeAcao, -1) == "*"
	local botao = pesado and string.sub(nomeAcao, 1, -2) or nomeAcao
	if botao == "M1" or botao == "M2" or botao == "P1" or botao == "P2" then
		if not livre or f.CdAtaque > 0 or f.Bloqueando then
			return
		end
		local id = golpeDoBotao(f, botao, pesado)
		if not id then
			return
		end
		local g = montarGolpe(id, pesado)
		f.Golpe = g
		f.Estado, f.Timer = "Atacando", g.Preparo
		f.CdAtaque = g.Recarga
		f.AtqN += 1
		f.UltAtaque, f.UltPesado, f.UltPreparo = id, pesado, g.Preparo
		if id == "Corte1" or id == "Corte2" then
			f.RitmoT = g.Recarga + Combate.JANELA_RITMO
		end
		table.insert(sim.Eventos, { T = "Ataque", De = nome(sim, f), Id = id, Pesado = pesado })
	elseif botao == "DesvioEsq" or botao == "DesvioDir" then
		if not livre or f.CdDesvio > 0 or f.ArT > 0 then
			return
		end
		f.Estado, f.Timer = "Desviando", Combate.DESVIO.Duracao
		f.DesvioLado = botao == "DesvioEsq" and -1 or 1
		f.DesvioN += 1
		f.CdDesvio = Combate.DESVIO.Recarga
		f.Bloqueando = false
	elseif botao == "Pular" then
		if f.ArT > 0 or f.CdPulo > 0 or not (livre or f.Estado == "Atacando") then
			return
		end
		f.ArT = Combate.PULO.Duracao
		f.CdPulo = Combate.PULO.Duracao + Combate.PULO.Recarga
		f.PuloN += 1
		f.Bloqueando = false
	elseif botao == "Esquivar" then
		if not (livre or f.Estado == "Atacando") or f.CdEsquiva > 0 then
			return
		end
		local d = type(acao) == "table" and typeof(acao.Dir) == "Vector2" and acao.Dir or mov
		local dir = d.Magnitude > 0.1 and d.Unit or -f.Olhar
		f.Estado, f.Timer = "Esquivando", Combate.ESQUIVA.Duracao
		f.Bloqueando = false
		f.VelPropria = dir * Combate.ESQUIVA.Velocidade
		f.CdEsquiva = Combate.ESQUIVA.Recarga
		f.Golpe = nil
		f.EsquivaN += 1
		f.EsquivaDir = dir
		table.insert(sim.Eventos, { T = "Esquiva", De = nome(sim, f) })
	elseif botao == "Habilidade" then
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
			f.Golpe = { Id = "GolpePesado", Coef = 0.9, Empurrao = 85, Alcance = 8, Quebra = true, Hab = id, Altura = "Meio", Atordoa = 0.5 }
		elseif id == "PulsoEletrico" then
			f.Estado, f.Timer = "Habilidade", 0.25
			f.Golpe = { Id = "PulsoEletrico", Coef = 0.5, Empurrao = 30, Alcance = 20, Cone = 0.75, Lento = true, Hab = id, Altura = "Meio", Atordoa = 0.3 }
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
	f.CdDesvio = math.max(0, f.CdDesvio - dt)
	f.CdPulo = math.max(0, f.CdPulo - dt)
	f.ArT = math.max(0, f.ArT - dt)
	f.RitmoT = math.max(0, f.RitmoT - dt)
	f.SeqT = math.max(0, f.SeqT - dt)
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
	-- no ar não dá para bloquear
	f.Bloqueando = ent.Bloq and f.Estado == "Livre" and f.ArT <= 0 or false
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
	if f.Estado == "Livre" or (f.Estado == "Desviando") then
		andar = mov * velocidadeMov(f) * (f.Estado == "Desviando" and 0.4 or 1)
	elseif f.Estado == "Atacando" and (o.Pos - f.Pos).Magnitude > Combate.DISTANCIA_MINIMA + 0.8 then
		-- passinho para frente no golpe (só se ainda não estiver colado: senão vira um trator empurrando o outro)
		local g = f.Golpe
		andar = f.Olhar * ((g and g.Pesado) and 7 or 3.5)
	end
	if f.ArT > 0 and f.Estado == "Livre" then
		andar *= 0.85 -- um pouco menos de controle no ar
	end
	f.Andando = andar.Magnitude
	-- andando, o robô para na beirada; só empurrão (golpe) joga para fora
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
-- Lê a ALTURA do golpe do adversário: tira a cabeça de socos/cortes, pula chutes, bloqueia o resto.
function Combate.decidirIA(sim: Sim, eu: Lutador, outro: Lutador, nivel: number, rng: Random, memoria: any): Entrada
	local ent: Entrada = { Mov = Vector2.zero, Bloq = false, Acoes = {} }
	if eu.Estado == "Caindo" then
		return ent
	end
	local d = outro.Pos - eu.Pos
	local dist = d.Magnitude
	local dir = dist > 0.01 and d.Unit or Vector2.new(1, 0)
	local perp = Vector2.new(-dir.Y, dir.X)
	-- longe da borda: se estiver perto, volta para o centro (às vezes com arrancada)
	local perigo = math.max(math.abs(eu.Pos.X), math.abs(eu.Pos.Y)) > Combate.LIMITE - 7
	if perigo then
		ent.Mov = (-eu.Pos).Unit
		if eu.CdEsquiva <= 0 and rng:NextNumber() < nivel * 0.5 then
			table.insert(ent.Acoes, { Nome = "Esquivar", Dir = (-eu.Pos).Unit })
		end
	elseif dist > 6.2 then
		-- aproxima, tentando ficar entre o adversário e o centro (para empurrá-lo para fora)
		local alvo = outro.Pos - (outro.Pos.Magnitude > 0.1 and outro.Pos.Unit or Vector2.new(1, 0)) * 5
		local v = alvo - eu.Pos
		ent.Mov = v.Magnitude > 0.1 and v.Unit or dir
		ent.Mov += perp * math.sin(os.clock() * 1.3 + (memoria.Fase or 0)) * 0.35
	else
		-- perto: rodeia um pouco
		ent.Mov = perp * (memoria.Lado or 1) * 0.4
	end
	-- reage ao golpe do outro conforme a altura
	local g = outro.Golpe
	local ameacado = (outro.Estado == "Atacando" or outro.Estado == "Habilidade") and g and dist < 10
	if ameacado then
		if memoria.Reacao == nil then
			if rng:NextNumber() < nivel then
				local r = rng:NextNumber()
				if g.Altura == "Alto" then
					memoria.Reacao = r < 0.55 and "Desvio" or "Bloq"
				elseif g.Altura == "Baixo" then
					memoria.Reacao = r < 0.5 and "Pulo" or "Bloq"
				else
					memoria.Reacao = r < 0.6 and "Bloq" or "Esq"
				end
				if g.Pesado and memoria.Reacao == "Bloq" then
					memoria.Reacao = "Esq" -- pesado quebra a guarda: melhor sair
				end
			else
				memoria.Reacao = "Nada"
			end
		end
		local r = memoria.Reacao
		if r == "Bloq" then
			ent.Bloq = true
		elseif r == "Desvio" then
			table.insert(ent.Acoes, rng:NextNumber() < 0.5 and "DesvioEsq" or "DesvioDir")
			memoria.Reacao = "Nada"
		elseif r == "Pulo" then
			table.insert(ent.Acoes, "Pular")
			memoria.Reacao = "Nada"
		elseif r == "Esq" then
			table.insert(ent.Acoes, { Nome = "Esquivar", Dir = (rng:NextNumber() < 0.5 and perp or -perp) - dir * 0.5 })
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
		if dist < 7 and eu.CdAtaque <= 0 and rng:NextNumber() < 0.3 + nivel * 0.55 then
			-- alterna mãos (PA, PA), às vezes chuta, às vezes pesado (mais se o outro está bloqueando)
			local r = rng:NextNumber()
			local botao
			if eu.Armado then
				botao = r < 0.75 and "M1" or (r < 0.88 and "M2" or (rng:NextNumber() < 0.5 and "P1" or "P2"))
			else
				memoria.Mao = memoria.Mao == "M1" and "M2" or "M1"
				botao = r < 0.72 and memoria.Mao or (rng:NextNumber() < 0.5 and "P1" or "P2")
			end
			local chancePesado = outro.Bloqueando and 0.35 + nivel * 0.3 or 0.08
			if rng:NextNumber() < chancePesado then
				botao ..= "*"
			end
			table.insert(ent.Acoes, botao)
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
		Armado = f.Armado,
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
		Ataque = f.UltAtaque,
		Pesado = f.UltPesado,
		Preparo = f.UltPreparo,
		AtqN = f.AtqN,
		Ritmo = f.Ritmo,
		DesvioLado = f.DesvioLado,
		DesvioN = f.DesvioN,
		NoAr = f.ArT > 0,
		PuloN = f.PuloN,
		EsquivaN = f.EsquivaN,
		EsquivaX = f.EsquivaDir.X,
		EsquivaZ = f.EsquivaDir.Y,
		Andando = f.Andando,
		Habilidade = f.Habilidade,
		HabilidadeNome = h and h.Nome or "",
		HabilidadeCusto = h and h.Custo or 0,
	}
end

return Combate
