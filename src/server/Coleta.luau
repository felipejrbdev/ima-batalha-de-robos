--!strict
-- Validação da coleta magnética no servidor (GDD 17.2 / 17.3).
-- O cliente só PEDE: "estou puxando estas sucatas com o círculo neste centro".
-- O servidor confere zona, distância, círculo, frequência e disponibilidade; reserva a sucata,
-- avisa todos os clientes para animarem o voo e remove a sucata quando o voo termina.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Zonas = require(ReplicatedStorage.Shared.Zonas)
local Sucatas = require(script.Parent.Sucatas)
local Remotos = require(script.Parent.Remotos)
local Recompensas = require(script.Parent.Recompensas)
local Dados = require(script.Parent.Dados)

local Coleta = {}

type Estado = { ultimoPedido: number, ultimoEstado: number, voando: number }
local estados: { [Player]: Estado } = {}

local function estadoDe(j: Player): Estado
	local e = estados[j]
	if not e then
		e = { ultimoPedido = 0, ultimoEstado = 0, voando = 0 }
		estados[j] = e
	end
	return e
end

local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function raizValida(j: Player): BasePart?
	local char = j.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	local raiz = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hum or hum.Health <= 0 or not raiz then
		return nil
	end
	return raiz
end

local function pontaIma(j: Player, raiz: BasePart): Vector3
	local char = j.Character
	local mochila = char and char:FindFirstChild("MochilaIma")
	local ponta = mochila and mochila:FindFirstChild("PontaIma", true) :: Attachment?
	return ponta and ponta.WorldPosition or (raiz.Position + Vector3.new(0, 3.5, 0))
end

local function aoPedirColeta(jogador: Player, centro: any, lista: any)
	local e = estadoDe(jogador)
	local agora = os.clock()
	-- frequência (com folga para variação de rede)
	if agora - e.ultimoPedido < Config.Ima.IntervaloPedido * 0.6 then
		return
	end
	e.ultimoPedido = agora
	if typeof(centro) ~= "Vector3" or type(lista) ~= "table" or #lista > Config.Ima.MaxPorPedido then
		return
	end
	local raiz = raizValida(jogador)
	local zona = raiz and Zonas.zonaEm(raiz.Position)
	if not raiz or not zona then
		return
	end
	local perfil = Dados.obter(jogador)
	if not perfil or not perfil.ZonasDesbloqueadas[(zona:GetAttribute("ZonaId") :: string?) or ""] then
		return
	end
	local nivel = Config.ima(jogador:GetAttribute("ImaId") :: string?)
	local raio = nivel.Raio
	-- o centro do círculo precisa estar onde o círculo do jogador poderia estar
	local distCentro = (plano(centro) - plano(raiz.Position)).Magnitude
	if distCentro > raio + Config.Ima.DistanciaBorda + 4 or math.abs(centro.Y - raiz.Position.Y) > 15 then
		return
	end
	local pasta = Sucatas.pasta()
	local alvo = pontaIma(jogador, raiz)
	for _, sucata in lista do
		if e.voando >= Config.Ima.MaxVoandoPorJogador then
			break
		end
		if typeof(sucata) ~= "Instance" or not sucata:IsA("Model") or sucata.Parent ~= pasta then
			continue
		end
		if sucata:GetAttribute("Puxada") then
			continue
		end
		local pos = sucata:GetPivot().Position
		if (plano(pos) - plano(centro)).Magnitude > raio + 1.5 or math.abs(pos.Y - centro.Y) > 8 then
			continue
		end
		-- reserva e anima
		sucata:SetAttribute("Puxada", true)
		e.voando += 1
		local dist = (alvo - pos).Magnitude
		local duracao = math.clamp(
			dist / (Config.Ima.VelocidadeVooBase * nivel.Velocidade),
			Config.Ima.DuracaoVooMin,
			Config.Ima.DuracaoVooMax
		) + Config.Ima.TempoArranque
		Remotos.SucataPuxada:FireAllClients(sucata, jogador, duracao)
		task.delay(duracao + 0.1, function()
			e.voando = math.max(0, e.voando - 1)
			if sucata.Parent == pasta then
				-- recompensa calculada no servidor (lê atributos antes de destruir)
				if jogador.Parent then
					Recompensas.sucataColetada(jogador, sucata)
				end
				Sucatas.removerColetada(sucata)
			end
		end)
	end
end

local function aoMudarEstado(jogador: Player, ativo: any)
	local e = estadoDe(jogador)
	local agora = os.clock()
	if agora - e.ultimoEstado < 0.05 or type(ativo) ~= "boolean" then
		return
	end
	e.ultimoEstado = agora
	local raiz = raizValida(jogador)
	local char = jogador.Character
	if char then
		char:SetAttribute("ImaAtivo", ativo and raiz ~= nil and Zonas.zonaEm(raiz.Position) ~= nil)
	end
end

-- Sucatas de um tonel quebrado pelo robô: voam sozinhas até o dono (sem precisar do ímã ligado,
-- de qualquer distância). Mesmo voo/recompensa da coleta normal.
function Coleta.puxarParaJogador(jogador: Player, lista: { Model })
	local pasta = Sucatas.pasta()
	for i, sucata in lista do
		if sucata.Parent ~= pasta or sucata:GetAttribute("Puxada") then
			continue
		end
		sucata:SetAttribute("Puxada", true)
		local raiz = raizValida(jogador)
		local pos = sucata:GetPivot().Position
		local alvo = raiz and pontaIma(jogador, raiz) or pos
		local dist = (alvo - pos).Magnitude
		-- longe voa mais rápido; um pequeno escalonamento faz uma "chuva" de sucatas
		local duracao = math.clamp(dist / (Config.Ima.VelocidadeVooBase * 1.4), Config.Ima.DuracaoVooMin, 1.8) + Config.Ima.TempoArranque + i * 0.05
		Remotos.SucataPuxada:FireAllClients(sucata, jogador, duracao)
		task.delay(duracao + 0.1, function()
			if sucata.Parent == pasta then
				if jogador.Parent then
					Recompensas.sucataColetada(jogador, sucata)
				end
				Sucatas.removerColetada(sucata)
			end
		end)
	end
end

function Coleta.iniciar()
	Remotos.PedirColeta.OnServerEvent:Connect(aoPedirColeta)
	Remotos.EstadoIma.OnServerEvent:Connect(aoMudarEstado)
	Players.PlayerRemoving:Connect(function(j)
		estados[j] = nil
	end)
end

return Coleta
