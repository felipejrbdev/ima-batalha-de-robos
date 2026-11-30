--!strict
-- Sessões de batalha em TEMPO REAL no servidor. O servidor roda a simulação (Shared.Combate) a 30 Hz,
-- aplica as entradas do jogador (validadas: vetor limitado, ações sujeitas a recarga/energia na própria
-- simulação) e manda o estado para o cliente desenhar. Modos: Treino e PvE (Facil/Normal/Dificil).
-- Casual/Competitivo (PvP): a mesma simulação com o OUTRO JOGADOR no lugar da IA. Só acontece no servidor
-- reservado da arena (server/Arena), depois do matchmaking global (server/Matchmaking).
-- Lado A = jogador A; lado B = jogador B. Cada cliente recebe o estado "do seu ponto de vista"
-- (Jogador = ele mesmo), então o cliente é o mesmo do PvE.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Combate = require(ReplicatedStorage.Shared.Combate)
local Remotos = require(script.Parent.Remotos)
local Dados = require(script.Parent.Dados)
local Missoes = require(script.Parent.Missoes)

local Batalha = {}

local rng = Random.new()
local PASSO = 1 / 30
local CONTAGEM = 3 -- segundos de "3, 2, 1, JÁ!"
local ACOES_VALIDAS = {
	M1 = true, M2 = true, P1 = true, P2 = true,
	["M1*"] = true, ["M2*"] = true, ["P1*"] = true, ["P2*"] = true,
	DesvioEsq = true, DesvioDir = true, Pular = true, Esquivar = true, Habilidade = true,
}

-- [hipótese] dificuldades
local DIFICULDADES = {
	Treino = { Raridades = { "Comum" }, Mult = 0.7, Nivel = 0.1, Dinheiro = 0, XP = 0, XPDerrota = 0 },
	Facil = { Raridades = { "Comum" }, Mult = 0.85, Nivel = 0.3, Dinheiro = 40, XP = 20, XPDerrota = 5 },
	Normal = { Raridades = { "Comum", "Incomum" }, Mult = 1.0, Nivel = 0.55, Dinheiro = 90, XP = 40, XPDerrota = 10 },
	Dificil = { Raridades = { "Incomum", "Rara", "Épica" }, Mult = 1.1, Nivel = 0.85, Dinheiro = 180, XP = 80, XPDerrota = 15 },
}
local NOMES = { "Sucatão", "Lata-Velha", "Engrenagildo", "Parafuso Bravo", "Ferrugem", "Chapa-Quente", "Biela", "Torquinho" }
local HABILIDADES_IA = { "GolpePesado", "Sobrecarga", "EscudoMagnetico", "PulsoEletrico", "Reparacao" }

type Sessao = {
	Jogador: Player,
	Modo: string,
	Dif: string,
	Sim: Combate.Sim,
	Entrada: Combate.Entrada,
	MemoriaIA: any,
	Contagem: number,
	ProxIA: number,
	EntradaIA: Combate.Entrada,
	Ativa: boolean,
	Encerrando: boolean?,
	Parado: boolean?, -- treino: inimigo parado
	NivelIA: number?, -- habilidade da IA ajustada ao nível do jogador
	PvP: boolean?, -- jogador contra jogador (EntradaIA = entrada do jogador B)
	JogadorB: Player?,
}
local sessoes: { [Player]: Sessao } = {}

-- O inimigo do PvE acompanha o jogador: cada peça dele tem a raridade da peça do robô do jogador
-- naquele slot (Fácil -1, Normal igual, Difícil +1). Treino continua com peças comuns.
local AJUSTE_RARIDADE = { Treino = -99, Facil = -1, Normal = 0, Dificil = 1 }
local function inimigoPara(dif: string, pecasJogador: { [string]: string }?, nivel: number?): Combate.Lutador
	local cfg = DIFICULDADES[dif]
	local Config = require(ReplicatedStorage.Shared.Config)
	local ordem = {}
	for i, r in Config.Raridades do
		ordem[r.Nome] = i
	end
	local pecas = {}
	for _, slot in Pecas.Slots do
		local opcoes = {}
		local alvo: string? = nil
		if pecasJogador and dif ~= "Treino" then
			local pj = pecasJogador[slot] and Pecas.obter(pecasJogador[slot])
			local base = pj and ordem[pj.Raridade] or 1
			local k = math.clamp(base + AJUSTE_RARIDADE[dif], 1, #Config.Raridades)
			-- desce até achar uma raridade que exista nesse slot
			while k >= 1 and not alvo do
				for _, p in Pecas.Catalogo do
					if p.Slot == slot and p.Raridade == Config.Raridades[k].Nome then
						alvo = p.Raridade
					end
				end
				k -= 1
			end
		end
		for id, p in Pecas.Catalogo do
			if p.Slot == slot and (if alvo then p.Raridade == alvo else table.find(cfg.Raridades, p.Raridade) ~= nil) then
				table.insert(opcoes, id)
			end
		end
		local _ = nivel
		if #opcoes == 0 and Pecas.KitInicial[slot] then
			opcoes = { Pecas.KitInicial[slot] }
		end
		-- arma é opcional: às vezes o inimigo luta só com os punhos
		if #opcoes > 0 and not (slot == "Arma" and rng:NextNumber() < 0.35) then
			table.sort(opcoes)
			pecas[slot] = opcoes[rng:NextInteger(1, #opcoes)]
		end
	end
	local hab = dif == "Treino" and "GolpePesado" or HABILIDADES_IA[rng:NextInteger(1, #HABILIDADES_IA)]
	-- experiência: o MK do nome segue o nível do jogador
	local mk = nivel and math.max(1, math.floor(nivel)) or rng:NextInteger(1, 9)
	return Combate.novoLutador(NOMES[rng:NextInteger(1, #NOMES)] .. " MK-" .. mk, pecas, hab, cfg.Mult)
end

local function estado(s: Sessao, lado: string?): { [string]: any }
	local eu, outro = s.Sim.A, s.Sim.B
	if lado == "B" then
		eu, outro = s.Sim.B, s.Sim.A
	end
	return {
		Modo = s.Modo,
		Tempo = s.Sim.T,
		Contagem = s.Contagem,
		Parado = s.Parado == true,
		PvP = s.PvP == true,
		Jogador = Combate.publico(eu),
		Inimigo = Combate.publico(outro),
	}
end

-- lado do jogador na sessão
local function ladoDe(s: Sessao, j: Player): string
	return (s.PvP and s.JogadorB == j) and "B" or "A"
end

-- eventos vistos pelo lado B: "De" trocado (A <-> B)
local function eventosDoLado(eventos: { any }, lado: string): { any }
	if lado == "A" then
		return eventos
	end
	local l = {}
	for i, ev in eventos do
		local c = table.clone(ev)
		if c.De == "A" then
			c.De = "B"
		elseif c.De == "B" then
			c.De = "A"
		end
		l[i] = c
	end
	return l
end

-- ganchos (server/Arena): fim de uma luta PvP
Batalha.aoFimPvP = {} :: { (Sessao) -> () }

-- Elo simples para o Competitivo
local K_ELO = 32
local function deltaElo(ra: number, rb: number, placar: number): number
	local esperado = 1 / (1 + 10 ^ ((rb - ra) / 400))
	return math.floor(K_ELO * (placar - esperado) + 0.5)
end
local PREMIO_PVP = {
	Casual = { Dinheiro = 150, XP = 50, XPDerrota = 20 },
	Competitivo = { Dinheiro = 250, XP = 80, XPDerrota = 25 },
}

local function finalizarPvP(s: Sessao, resultadoA: string, motivo: string?)
	s.Ativa = false
	local jA, jB = s.Jogador, s.JogadorB :: Player
	local cfg = PREMIO_PVP[s.Modo]
	local pA, pB = Dados.obter(jA) :: any, Dados.obter(jB) :: any
	local placarA = resultadoA == "Vitoria" and 1 or (resultadoA == "Derrota" and 0 or 0.5)
	local dA, dB = 0, 0
	if s.Modo == "Competitivo" and pA and pB then
		dA = deltaElo(pA.Rating or 0, pB.Rating or 0, placarA)
		dB = deltaElo(pB.Rating or 0, pA.Rating or 0, 1 - placarA)
	end
	local inverso = { Vitoria = "Derrota", Derrota = "Vitoria", Empate = "Empate" }
	for _, lado in { "A", "B" } do
		local j = lado == "A" and jA or jB
		local res = lado == "A" and resultadoA or inverso[resultadoA]
		local p = lado == "A" and pA or pB
		local dRating = lado == "A" and dA or dB
		j:SetAttribute("EmBatalha", nil)
		if j.Parent and p then
			local dinheiro, xp = 0, cfg.XPDerrota
			if res == "Vitoria" then
				dinheiro, xp = cfg.Dinheiro, cfg.XP
				Missoes.evento(j, "Vitoria", 1)
			elseif res == "Empate" then
				dinheiro, xp = math.floor(cfg.Dinheiro * 0.3), math.floor(cfg.XP * 0.5)
			end
			if dRating ~= 0 then
				p.Rating = math.max(0, (p.Rating or 0) + dRating)
			end
			Dados.adicionarDinheiro(j, dinheiro)
			Dados.adicionarXP(j, xp)
			Dados.marcarAlterado(j)
			task.spawn(Dados.salvar, j) -- resultado da partida salvo na hora
			-- quem abandonou não recebe a mensagem; o motivo vale para os dois
			Remotos.EstadoBatalha:FireClient(j, { Estado = estado(s, lado), Fim = { Resultado = res, Motivo = motivo, Dinheiro = dinheiro, XP = xp, Rating = s.Modo == "Competitivo" and dRating or nil } })
		end
		sessoes[j] = nil
	end
	for _, f in Batalha.aoFimPvP do
		task.spawn(f, s)
	end
end

local function finalizar(s: Sessao, resultado: string, motivo: string?)
	if s.PvP then
		finalizarPvP(s, resultado, motivo)
		return
	end
	s.Ativa = false
	local cfg = DIFICULDADES[s.Dif]
	local dinheiro, xp = 0, 0
	if s.Modo ~= "Treino" then
		if resultado == "Vitoria" then
			dinheiro, xp = cfg.Dinheiro, cfg.XP
		elseif resultado == "Empate" then
			dinheiro, xp = math.floor(cfg.Dinheiro * 0.3), math.floor(cfg.XP * 0.5)
		else
			xp = cfg.XPDerrota
		end
	end
	s.Jogador:SetAttribute("EmBatalha", nil) -- os outros jogadores voltam a ver o robô companheiro
	if resultado == "Vitoria" then
		Missoes.evento(s.Jogador, "Vitoria", 1)
	end
	if s.Jogador.Parent then
		Dados.adicionarDinheiro(s.Jogador, dinheiro)
		Dados.adicionarXP(s.Jogador, xp)
		Remotos.EstadoBatalha:FireClient(s.Jogador, { Estado = estado(s), Fim = { Resultado = resultado, Motivo = motivo, Dinheiro = dinheiro, XP = xp } })
	end
	sessoes[s.Jogador] = nil
end

local function passo(s: Sessao, dt: number)
	if s.Contagem > 0 then
		s.Contagem = math.max(0, s.Contagem - dt)
		return
	end
	-- IA decide em intervalos (tempo de reação)
	local cfg = DIFICULDADES[s.Dif]
	s.ProxIA -= dt
	if s.PvP then
		-- PvP: EntradaIA é a entrada do jogador B
	elseif s.Parado then
		-- treino: boneco parado para testar combos
		s.EntradaIA = { Mov = Vector2.zero, Bloq = false, Acoes = {} }
	elseif s.ProxIA <= 0 then
		local nivelIA = s.NivelIA or cfg.Nivel
		s.EntradaIA = Combate.decidirIA(s.Sim, s.Sim.B, s.Sim.A, nivelIA, rng, s.MemoriaIA)
		s.ProxIA = 0.32 - nivelIA * 0.2
	end
	Combate.passo(s.Sim, dt, s.Entrada, s.EntradaIA)
	-- ações são de um passo só
	table.clear(s.Entrada.Acoes)
	table.clear(s.EntradaIA.Acoes)
end

local function enviar(s: Sessao)
	local eventos = s.Sim.Eventos
	s.Sim.Eventos = {}
	if s.Jogador.Parent then
		Remotos.EstadoBatalha:FireClient(s.Jogador, { Estado = estado(s, "A"), Eventos = eventos })
	end
	local b = s.JogadorB
	if s.PvP and b and b.Parent then
		Remotos.EstadoBatalha:FireClient(b, { Estado = estado(s, "B"), Eventos = eventosDoLado(eventos, "B") })
	end
end

local acumulado = 0
local function tick(dt: number)
	acumulado += dt
	if acumulado < PASSO then
		return
	end
	local n = math.min(4, math.floor(acumulado / PASSO))
	acumulado -= n * PASSO
	local vistas = {}
	for _, s in sessoes do
		if s.Ativa and not vistas[s] then
			vistas[s] = true
			for _ = 1, n do
				passo(s, PASSO)
			end
			enviar(s)
			local f = s.Sim.Fim
			if f and not s.Encerrando then
				-- espera a queda / o golpe final aparecer antes de mostrar o resultado
				s.Encerrando = true
				task.delay(s.Sim.Motivo == "Fora" and 1.3 or 0.8, function()
					if s.Ativa then
						finalizar(s, f == "A" and "Vitoria" or (f == "B" and "Derrota" or "Empate"), s.Sim.Motivo)
					end
				end)
			end
		end
	end
end

local function pecasDoRobo(perfil: any, indiceRobo: any): { [string]: string }
	local pecas = {}
	local robos = perfil.Robos
	local escolhido = type(indiceRobo) == "number" and robos and robos[indiceRobo]
	local montagem = escolhido and escolhido.Pecas or perfil.Robo
	for _, slot in Pecas.Slots do
		local uid = montagem[slot]
		local inst = uid and perfil.Pecas[uid]
		pecas[slot] = inst and inst.Id or nil
	end
	return pecas
end
Batalha.pecasDoRobo = pecasDoRobo

-- Luta PvP (chamada pelo servidor da arena quando os dois jogadores chegaram)
function Batalha.iniciarPvP(jA: Player, jB: Player, modo: string, roboA: number?, roboB: number?): (boolean, string?)
	local pA, pB = Dados.obter(jA), Dados.obter(jB)
	if not pA or not pB then
		return false, "Perfil não carregado."
	end
	local pecasA, pecasB = pecasDoRobo(pA, roboA), pecasDoRobo(pB, roboB)
	if not Pecas.completo(pecasA) or not Pecas.completo(pecasB) then
		return false, "Robô incompleto."
	end
	local s: Sessao = {
		Jogador = jA,
		JogadorB = jB,
		PvP = true,
		Modo = modo,
		Dif = "Normal",
		Sim = Combate.novaSim(Combate.novoLutador(jA.DisplayName, pecasA), Combate.novoLutador(jB.DisplayName, pecasB)),
		Entrada = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		MemoriaIA = {},
		Contagem = CONTAGEM + 1,
		ProxIA = 0,
		EntradaIA = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		Ativa = true,
	}
	sessoes[jA] = s
	sessoes[jB] = s
	jA:SetAttribute("EmBatalha", true)
	jB:SetAttribute("EmBatalha", true)
	-- o cliente começa a luta ao receber "Comecar" (não foi ele que pediu)
	Remotos.EstadoBatalha:FireClient(jA, { Comecar = true, Estado = estado(s, "A") })
	Remotos.EstadoBatalha:FireClient(jB, { Comecar = true, Estado = estado(s, "B") })
	return true
end

local function iniciar(j: Player, modo: any, dif: any, indiceRobo: any): (boolean, any)
	if sessoes[j] then
		return false, "Você já está em uma batalha."
	end
	if modo == "Casual" or modo == "Competitivo" then
		return false, "Use Procurar partida."
	end
	if modo ~= "Treino" and modo ~= "PvE" then
		return false, "Modo inválido."
	end
	if modo == "Treino" then
		dif = "Treino"
	elseif type(dif) ~= "string" or not DIFICULDADES[dif] or dif == "Treino" then
		return false, "Dificuldade inválida."
	end
	local perfil = Dados.obter(j)
	if not perfil then
		return false, "Perfil não carregado."
	end
	local pecas = pecasDoRobo(perfil, indiceRobo)
	-- robô incompleto não é usável (sem peças "emprestadas" do kit)
	if not Pecas.completo(pecas) then
		return false, "Este robô está incompleto. Monte cabeça, tronco, braços e pernas na Oficina."
	end
	local s: Sessao = {
		Jogador = j,
		Modo = modo,
		Dif = dif,
		Sim = Combate.novaSim(Combate.novoLutador(j.DisplayName, pecas), inimigoPara(dif, pecas, (perfil :: any).Nivel)),
		NivelIA = dif ~= "Treino" and math.clamp(DIFICULDADES[dif].Nivel + ((perfil :: any).Nivel or 1) * 0.012 - 0.012, 0, 0.95) or nil,
		Entrada = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		MemoriaIA = { Fase = rng:NextNumber(0, 6), Lado = 1 },
		Contagem = CONTAGEM + 1, -- +1 s da entrada na arena
		ProxIA = 0,
		EntradaIA = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		Ativa = true,
	}
	sessoes[j] = s
	j:SetAttribute("EmBatalha", true) -- o robô companheiro some do mundo enquanto luta
	return true, estado(s)
end

function Batalha.iniciar()
	Remotos.IniciarBatalha.OnServerInvoke = iniciar
	-- movimento + bloqueio contínuos
	Remotos.InputBatalha.OnServerEvent:Connect(function(j, x, z, bloq)
		local s = sessoes[j]
		if not s or type(x) ~= "number" or type(z) ~= "number" or x ~= x or z ~= z then
			return
		end
		local v = Vector2.new(math.clamp(x, -1, 1), math.clamp(z, -1, 1))
		local ent = ladoDe(s, j) == "B" and s.EntradaIA or s.Entrada
		ent.Mov = v.Magnitude > 1 and v.Unit or v
		ent.Bloq = bloq == true
	end)
	-- ações pontuais (a simulação ignora o que estiver em recarga / sem energia)
	-- golpes: M1/M2 (mouse), P1/P2 (Shift + mouse = chute), "*" no fim = pesado (R)
	Remotos.AcaoBatalha.OnServerEvent:Connect(function(j, acao, x, z)
		local s = sessoes[j]
		if s and acao == "AlternarParado" and s.Modo == "Treino" then
			s.Parado = not s.Parado
			return
		end
		if not s or type(acao) ~= "string" or not ACOES_VALIDAS[acao] then
			return
		end
		local ent = ladoDe(s, j) == "B" and s.EntradaIA or s.Entrada
		if #ent.Acoes >= 3 then
			return
		end
		if acao == "Esquivar" then
			-- direção da arrancada (Shift, Shift + WASD); sem direção = para trás
			local dir = Vector2.zero
			if type(x) == "number" and type(z) == "number" and x == x and z == z then
				dir = Vector2.new(math.clamp(x, -1, 1), math.clamp(z, -1, 1))
			end
			table.insert(ent.Acoes, { Nome = "Esquivar", Dir = dir })
		else
			table.insert(ent.Acoes, acao)
		end
	end)
	Remotos.SairBatalha.OnServerEvent:Connect(function(j)
		local s = sessoes[j]
		if s and s.Ativa and not s.Sim.Fim then
			-- resultado sempre do ponto de vista do lado A
			finalizar(s, ladoDe(s, j) == "A" and "Derrota" or "Vitoria", "Desistiu")
		end
	end)
	Players.PlayerRemoving:Connect(function(j)
		local s = sessoes[j]
		if s and s.PvP and s.Ativa then
			-- saiu no meio da luta PvP: o outro vence
			finalizar(s, ladoDe(s, j) == "A" and "Derrota" or "Vitoria", "Abandonou")
		end
		sessoes[j] = nil
	end)
	RunService.Heartbeat:Connect(tick)
end

return Batalha
