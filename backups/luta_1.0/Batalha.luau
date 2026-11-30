--!strict
-- Sessões de batalha em TEMPO REAL no servidor. O servidor roda a simulação (Shared.Combate) a 30 Hz,
-- aplica as entradas do jogador (validadas: vetor limitado, ações sujeitas a recarga/energia na própria
-- simulação) e manda o estado para o cliente desenhar. Modos: Treino e PvE (Facil/Normal/Dificil).
-- Casual/Competitivo (PvP) usarão a mesma simulação com outro jogador no lugar da IA.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Combate = require(ReplicatedStorage.Shared.Combate)
local Remotos = require(script.Parent.Remotos)
local Dados = require(script.Parent.Dados)

local Batalha = {}

local rng = Random.new()
local PASSO = 1 / 30
local CONTAGEM = 3 -- segundos de "3, 2, 1, LUTE!"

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
}
local sessoes: { [Player]: Sessao } = {}

local function inimigoPara(dif: string): Combate.Lutador
	local cfg = DIFICULDADES[dif]
	local pecas = {}
	for _, slot in Pecas.Slots do
		local opcoes = {}
		for id, p in Pecas.Catalogo do
			if p.Slot == slot and table.find(cfg.Raridades, p.Raridade) then
				table.insert(opcoes, id)
			end
		end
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
	return Combate.novoLutador(NOMES[rng:NextInteger(1, #NOMES)] .. " MK-" .. rng:NextInteger(1, 9), pecas, hab, cfg.Mult)
end

local function estado(s: Sessao): { [string]: any }
	return {
		Modo = s.Modo,
		Tempo = s.Sim.T,
		Contagem = s.Contagem,
		Jogador = Combate.publico(s.Sim.A),
		Inimigo = Combate.publico(s.Sim.B),
	}
end

local function finalizar(s: Sessao, resultado: string, motivo: string?)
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
	if s.ProxIA <= 0 then
		s.EntradaIA = Combate.decidirIA(s.Sim, s.Sim.B, s.Sim.A, cfg.Nivel, rng, s.MemoriaIA)
		s.ProxIA = 0.32 - cfg.Nivel * 0.2
	end
	Combate.passo(s.Sim, dt, s.Entrada, s.EntradaIA)
	-- ações são de um passo só
	table.clear(s.Entrada.Acoes)
	table.clear(s.EntradaIA.Acoes)
end

local function enviar(s: Sessao)
	if not s.Jogador.Parent then
		return
	end
	local eventos = s.Sim.Eventos
	s.Sim.Eventos = {}
	Remotos.EstadoBatalha:FireClient(s.Jogador, { Estado = estado(s), Eventos = eventos })
end

local acumulado = 0
local function tick(dt: number)
	acumulado += dt
	if acumulado < PASSO then
		return
	end
	local n = math.min(4, math.floor(acumulado / PASSO))
	acumulado -= n * PASSO
	for _, s in sessoes do
		if s.Ativa then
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

local function iniciar(j: Player, modo: any, dif: any): (boolean, any)
	if sessoes[j] then
		return false, "Você já está em uma batalha."
	end
	if modo == "Casual" or modo == "Competitivo" then
		return false, "PvP em breve!"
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
	local pecas = {}
	for _, slot in Pecas.Slots do
		local uid = perfil.Robo[slot]
		local inst = uid and perfil.Pecas[uid]
		pecas[slot] = inst and inst.Id or Pecas.KitInicial[slot]
	end
	local s: Sessao = {
		Jogador = j,
		Modo = modo,
		Dif = dif,
		Sim = Combate.novaSim(Combate.novoLutador(j.DisplayName, pecas), inimigoPara(dif)),
		Entrada = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		MemoriaIA = { Fase = rng:NextNumber(0, 6), Lado = 1 },
		Contagem = CONTAGEM + 1, -- +1 s da entrada na arena
		ProxIA = 0,
		EntradaIA = { Mov = Vector2.zero, Bloq = false, Acoes = {} },
		Ativa = true,
	}
	sessoes[j] = s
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
		s.Entrada.Mov = v.Magnitude > 1 and v.Unit or v
		s.Entrada.Bloq = bloq == true
	end)
	-- ações pontuais (a simulação ignora o que estiver em recarga / sem energia)
	Remotos.AcaoBatalha.OnServerEvent:Connect(function(j, acao)
		local s = sessoes[j]
		if not s or (acao ~= "Atacar" and acao ~= "Esquivar" and acao ~= "Habilidade") then
			return
		end
		if #s.Entrada.Acoes < 3 then
			table.insert(s.Entrada.Acoes, acao)
		end
	end)
	Remotos.SairBatalha.OnServerEvent:Connect(function(j)
		local s = sessoes[j]
		if s and s.Ativa and not s.Sim.Fim then
			finalizar(s, "Derrota", "Desistiu")
		end
	end)
	Players.PlayerRemoving:Connect(function(j)
		sessoes[j] = nil
	end)
	RunService.Heartbeat:Connect(tick)
end

return Batalha
