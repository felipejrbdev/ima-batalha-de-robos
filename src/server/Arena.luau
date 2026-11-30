--!strict
-- Servidor RESERVADO da arena PvP (criado pelo Matchmaking com TeleportService:ReserveServer).
-- É o mesmo place: aqui o servidor só recebe os dois jogadores da partida, espera os perfis carregarem
-- (a trava de sessão do Dados garante que o servidor de origem já salvou), começa a luta e, no fim,
-- manda cada um de volta para um servidor público do jogo.
-- Se o oponente não chegar em 45 s, ninguém perde nada: os dois voltam.

local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")

local Dados = require(script.Parent.Dados)
local Remotos = require(script.Parent.Remotos)
local Batalha = require(script.Parent.Batalha)

local Arena = {}

local ESPERA_OPONENTE = 45
local VOLTA_APOS_FIM = 10

local function ehServidorArena(): boolean
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

local partida: any = nil
local chegaram: { [number]: Player } = {}
local comecou = false
local terminou = false

local function voltar(j: Player)
	if not j.Parent then
		return
	end
	for tentativa = 1, 3 do
		local ok, erro = pcall(function()
			TeleportService:TeleportAsync(game.PlaceId, { j })
		end)
		if ok then
			return
		end
		warn("[Arena] volta falhou (" .. tentativa .. "): " .. tostring(erro))
		task.wait(2)
	end
	j:Kick("Partida encerrada. Entre no jogo de novo.")
end

local function voltarTodos(motivo: string?)
	for _, j in Players:GetPlayers() do
		if motivo then
			Dados.notificar(j, "Evento", { Icone = "⚔️", Titulo = motivo, Duracao = 4 })
		end
		task.delay(motivo and 3 or 0, voltar, j)
	end
end

local function tentarComecar()
	if comecou or not partida then
		return
	end
	local jA, jB = chegaram[partida.A], chegaram[partida.B]
	if not jA or not jB then
		return
	end
	comecou = true
	local robos = partida.Robos or {}
	local ok, erro = Batalha.iniciarPvP(jA, jB, partida.Modo, robos[tostring(partida.A)], robos[tostring(partida.B)])
	if not ok then
		warn("[Arena] não começou: " .. tostring(erro))
		terminou = true
		voltarTodos("A partida foi cancelada.")
	end
end

local ativado = false
local ativar: () -> ()

local function aoEntrar(j: Player)
	local dados = j:GetJoinData()
	local td = dados and dados.TeleportData
	if type(td) == "table" and td.Codigo and not partida then
		partida = td
		-- no Studio o teleporte reinicia a sessão sem servidor privado: os dados da partida ativam a arena
		if not ativado and game:GetService("RunService"):IsStudio() then
			ativar()
		end
	end
	if not ativado then
		return
	end
	if not partida or (j.UserId ~= partida.A and j.UserId ~= partida.B) or terminou then
		voltar(j) -- não faz parte desta partida
		return
	end
	-- espera o perfil carregar (o servidor de origem solta a trava ao teleportar)
	local t0 = os.clock()
	while j.Parent and not j:GetAttribute("PerfilCarregado") and os.clock() - t0 < 40 do
		task.wait(0.25)
	end
	if not j.Parent then
		return
	end
	chegaram[j.UserId] = j
	tentarComecar()
end

ativar = function()
	if ativado then
		return
	end
	ativado = true
	workspace:SetAttribute("ServidorArena", true) -- clientes mostram "esperando oponente"
	-- oponente não chegou
	task.delay(ESPERA_OPONENTE, function()
		if not comecou then
			terminou = true
			voltarTodos("O oponente não chegou. Voltando...")
		end
	end)
	-- fim da luta: volta todo mundo
	table.insert(Batalha.aoFimPvP, function()
		terminou = true
		task.wait(VOLTA_APOS_FIM)
		voltarTodos()
	end)
	Remotos.VoltarLobby.OnServerEvent:Connect(function(j)
		if terminou then
			voltar(j)
		end
	end)
	-- alguém saiu antes de começar: cancela
	Players.PlayerRemoving:Connect(function(j)
		if partida and not comecou and (j.UserId == partida.A or j.UserId == partida.B) then
			comecou = true
			terminou = true
			voltarTodos("O oponente saiu. Voltando...")
		end
	end)
end

function Arena.iniciar()
	if ehServidorArena() then
		ativar()
	end
	Players.PlayerAdded:Connect(aoEntrar)
	for _, j in Players:GetPlayers() do
		task.spawn(aoEntrar, j)
	end
end

return Arena
