--!strict
-- Matchmaking PvP GLOBAL (GDD 10.2): uma fila compartilhada por TODOS os servidores (MemoryStore).
-- • Cada jogador procurando tem uma entrada na fila do modo (Casual ou Competitivo) com nível/rating,
--   poder do robô escolhido e a hora em que começou a procurar. A entrada é renovada a cada 2 s
--   (some sozinha em 40 s se o servidor cair).
-- • Pareamento: primeiro só valor IGUAL; a faixa abre um pouquinho com o tempo de espera e tem um teto
--   pequeno para não ficar injusto:
--     Casual (nível):       0 → ±1 (10 s) → ±2 (25 s, máximo)
--     Competitivo (rating): ±25 → ±50 (10 s) → ±100 (25 s, máximo)
--   e o poder do robô protege contra desequilíbrio: o mais forte pode ter no máximo +20% (+35% após 25 s).
-- • Quem tem o UserId MENOR do par inicia (evita os dois servidores criarem duas partidas):
--   reserva a si mesmo, reserva o outro (UpdateAsync atômico), cria um servidor reservado (arena) e
--   grava a partida na entrada do outro. O servidor do outro vê isso na próxima renovação (≤ 2 s)
--   e teleporta o jogador para o mesmo servidor reservado.
-- • Teleporte só funciona no jogo PUBLICADO (no Studio a fila funciona, mas a viagem não).

local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Dados = require(script.Parent.Dados)
local Remotos = require(script.Parent.Remotos)
local Batalha = require(script.Parent.Batalha)

local Matchmaking = {}

local INTERVALO = 2
local EXPIRA = 40 -- s
local RESERVA_EXPIRA = 12 -- reserva sem partida há mais que isso = abandonada
local DESISTE_EM = 150 -- s procurando sem achar

local FAIXAS = {
	Casual = { { 0, 0 }, { 10, 1 }, { 25, 2 } },
	Competitivo = { { 0, 25 }, { 10, 50 }, { 25, 100 } },
}

local filas: { [string]: MemoryStoreSortedMap } = {}
local function fila(modo: string): MemoryStoreSortedMap
	if not filas[modo] then
		filas[modo] = MemoryStoreService:GetSortedMap("FilaPvP_" .. modo .. "_v1")
	end
	return filas[modo]
end

type Busca = { Modo: string, Robo: number, Desde: number, Valor: number, Poder: number, Nome: string }
local buscando: { [Player]: Busca } = {}

local function status(j: Player, dados: { [string]: any })
	if j.Parent then
		Remotos.StatusBusca:FireClient(j, dados)
	end
end

local function faixa(modo: string, espera: number): number
	local f = 0
	for _, d in FAIXAS[modo] do
		if espera >= d[1] then
			f = d[2]
		end
	end
	return f
end

local function poderOk(a: number, b: number, espera: number): boolean
	local maior, menor = math.max(a, b), math.max(1, math.min(a, b))
	return maior / menor <= (espera >= 25 and 1.35 or 1.2)
end

local function entrada(j: Player, b: Busca): { [string]: any }
	return { U = j.UserId, Nome = b.Nome, Valor = b.Valor, Poder = b.Poder, Desde = b.Desde, Robo = b.Robo, Tempo = os.time() }
end

local function chave(j: Player | number): string
	return tostring(typeof(j) == "Instance" and (j :: Player).UserId or j)
end

local function reservaLivre(v: any): boolean
	return not v.Reservado or os.time() - (v.Reservado.Em or 0) > RESERVA_EXPIRA
end

-- reserva atômica de uma entrada (para o par não ser pego por outro ao mesmo tempo)
local function reservar(mapa: MemoryStoreSortedMap, k: string, por: string): boolean
	local ok, res = pcall(function()
		return mapa:UpdateAsync(k, function(v: any, sortKey: any)
			if v and not v.Partida and reservaLivre(v) then
				v.Reservado = { Por = por, Em = os.time() }
				return v, sortKey
			end
			return nil
		end, EXPIRA)
	end)
	return ok and res ~= nil
end

local function soltar(mapa: MemoryStoreSortedMap, k: string, por: string)
	pcall(function()
		mapa:UpdateAsync(k, function(v: any, sortKey: any)
			if v and v.Reservado and v.Reservado.Por == por and not v.Partida then
				v.Reservado = nil
				return v, sortKey
			end
			return nil
		end, EXPIRA)
	end)
end

local function teleportar(j: Player, partida: any)
	buscando[j] = nil
	status(j, { Estado = "Achou", Oponente = partida.Nomes and partida.Nomes[chave(j) == tostring(partida.A) and "B" or "A"] or "?" })
	task.wait(1.2)
	if not j.Parent then
		return
	end
	local ok, erro = pcall(function()
		local opcoes = Instance.new("TeleportOptions")
		opcoes.ReservedServerAccessCode = partida.Codigo
		opcoes:SetTeleportData(partida)
		TeleportService:TeleportAsync(game.PlaceId, { j }, opcoes)
	end)
	if not ok then
		warn("[Matchmaking] teleporte falhou: " .. tostring(erro))
		status(j, { Estado = "Erro", Motivo = "TeleporteFalhou" })
	end
end

-- uma rodada de busca para um jogador
local function rodada(j: Player, b: Busca): boolean
	local mapa = fila(b.Modo)
	local minha = chave(j)
	-- 1) alguém já me pareou?
	local okGet, meu = pcall(function()
		return mapa:GetAsync(minha)
	end)
	if okGet and meu and meu.Partida then
		pcall(function()
			mapa:RemoveAsync(minha)
		end)
		task.spawn(teleportar, j, meu.Partida)
		return true
	end
	-- 2) renova minha entrada (mantém a reserva, se houver uma recente)
	pcall(function()
		mapa:UpdateAsync(minha, function(v: any)
			if v and v.Partida then
				return nil
			end
			local novo = entrada(j, b)
			if v and v.Reservado and not reservaLivre(v) then
				novo.Reservado = v.Reservado
			end
			return novo, b.Valor
		end, EXPIRA)
	end)
	-- 3) procura um par (só quem tem o UserId menor inicia)
	local okRange, itens = pcall(function()
		return mapa:GetRangeAsync(Enum.SortDirection.Ascending, 200)
	end)
	if not okRange or type(itens) ~= "table" then
		return false
	end
	local agora = os.time()
	local melhor, melhorDif = nil, math.huge
	for _, item in itens do
		local v = item.value
		if type(v) == "table" and item.key ~= minha and not v.Partida and reservaLivre(v) and agora - (v.Tempo or 0) < 10 then
			local espera = agora - math.min(b.Desde, v.Desde or agora)
			local dif = math.abs((v.Valor or 0) - b.Valor)
			if dif <= faixa(b.Modo, espera) and poderOk(b.Poder, v.Poder or 0, espera) and j.UserId < (v.U or 0) then
				if dif < melhorDif or (dif == melhorDif and melhor and (v.Desde or 0) < (melhor.value.Desde or 0)) then
					melhor, melhorDif = item, dif
				end
			end
		end
	end
	if not melhor then
		return false
	end
	-- 4) reserva eu + ele; cria a arena; avisa o outro pela entrada dele
	local outro = melhor.key
	if not reservar(mapa, minha, minha) then
		return false
	end
	if not reservar(mapa, outro, minha) then
		soltar(mapa, minha, minha)
		return false
	end
	local okReserva, codigo = pcall(function()
		return (TeleportService:ReserveServer(game.PlaceId))
	end)
	if not okReserva then
		soltar(mapa, outro, minha)
		soltar(mapa, minha, minha)
		if RunService:IsStudio() then
			status(j, { Estado = "Erro", Motivo = "SoPublicado", Oponente = melhor.value.Nome })
			buscando[j] = nil
			return true
		end
		warn("[Matchmaking] ReserveServer falhou: " .. tostring(codigo))
		return false
	end
	local partida = {
		Id = HttpService:GenerateGUID(false),
		Codigo = codigo,
		Modo = b.Modo,
		A = j.UserId,
		B = melhor.value.U,
		Nomes = { A = b.Nome, B = melhor.value.Nome },
		Robos = { [minha] = b.Robo, [outro] = melhor.value.Robo },
	}
	local okAviso = pcall(function()
		mapa:UpdateAsync(outro, function(v: any, sortKey: any)
			v = v or melhor.value
			v.Partida = partida
			return v, sortKey
		end, EXPIRA)
	end)
	if not okAviso then
		soltar(mapa, outro, minha)
		soltar(mapa, minha, minha)
		return false
	end
	pcall(function()
		mapa:RemoveAsync(minha)
	end)
	task.spawn(teleportar, j, partida)
	return true
end

local function procurar(j: Player, modo: any, indiceRobo: any): (boolean, string)
	if modo ~= "Casual" and modo ~= "Competitivo" then
		return false, "Modo inválido."
	end
	if buscando[j] then
		return false, "Você já está procurando."
	end
	if workspace:GetAttribute("ServidorArena") or j:GetAttribute("EmBatalha") then
		return false, "Você já está numa batalha."
	end
	local p = Dados.obter(j) :: any
	if not p then
		return false, "Perfil não carregado."
	end
	local idx = type(indiceRobo) == "number" and p.Robos[indiceRobo] and indiceRobo or p.RoboAtual
	local pecas = Batalha.pecasDoRobo(p, idx)
	if not Pecas.completo(pecas) then
		return false, "Este robô está incompleto. Monte cabeça, tronco, braços e pernas na Oficina."
	end
	local ids = {}
	for _, id in pecas do
		table.insert(ids, id)
	end
	local b: Busca = {
		Modo = modo,
		Robo = idx,
		Desde = os.time(),
		Valor = modo == "Competitivo" and (p.Rating or 0) or (p.Nivel or 1),
		Poder = Pecas.poder(Pecas.somar(ids)),
		Nome = j.DisplayName,
	}
	buscando[j] = b
	task.spawn(function()
		while buscando[j] == b and j.Parent do
			local espera = os.time() - b.Desde
			status(j, { Estado = "Procurando", Modo = modo, Tempo = espera, Faixa = faixa(modo, espera) })
			if espera > DESISTE_EM then
				buscando[j] = nil
				status(j, { Estado = "Erro", Motivo = "NinguemAchado" })
				break
			end
			if rodada(j, b) then
				break
			end
			task.wait(INTERVALO)
		end
		-- saiu da busca sem partida: tira a entrada da fila
		if buscando[j] ~= b then
			local okGet, v = pcall(function()
				return fila(modo):GetAsync(chave(j))
			end)
			if okGet and v and not v.Partida then
				pcall(function()
					fila(modo):RemoveAsync(chave(j))
				end)
			end
		end
	end)
	return true, "Procurando..."
end

function Matchmaking.iniciar()
	Remotos.ProcurarPartida.OnServerInvoke = procurar
	Remotos.CancelarBusca.OnServerEvent:Connect(function(j)
		if buscando[j] then
			buscando[j] = nil
			status(j, { Estado = "Cancelado" })
		end
	end)
	Players.PlayerRemoving:Connect(function(j)
		buscando[j] = nil
	end)
	TeleportService.TeleportInitFailed:Connect(function(j, resultado, msg)
		warn("[Matchmaking] TeleportInitFailed", j, resultado, msg)
		status(j, { Estado = "Erro", Motivo = "TeleporteFalhou" })
	end)
end

return Matchmaking
