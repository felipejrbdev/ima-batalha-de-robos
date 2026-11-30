--!strict
-- Controle do ímã no cliente (GDD 4.2).
-- • Círculo no chão, à frente, seguindo a direção da câmera: só a BORDA, fina e pontilhada (traços
--   vermelhos girando devagar); o centro é transparente.
-- • O círculo SÓ aparece dentro de zonas de coleta (tag "ZonaColeta"); no HUB e corredores fica oculto.
-- • AUTOMÁTICO: dentro da zona o ímã puxa sozinho as sucatas que caem no círculo (sem clicar).
--   O botão esquerdo ficou livre para mandar o robô num tonel (ver Companheiro).
-- • O cliente só pede; o servidor valida (ver server/Coleta).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Zonas = require(ReplicatedStorage.Shared:WaitForChild("Zonas"))
local AnimacaoSucata = require(script.Parent:WaitForChild("AnimacaoSucata"))

local remotos = ReplicatedStorage:WaitForChild("Remotos")
local PedirColeta = remotos:WaitForChild("PedirColeta") :: RemoteEvent
local EstadoIma = remotos:WaitForChild("EstadoIma") :: RemoteEvent
local SucataPuxada = remotos:WaitForChild("SucataPuxada") :: RemoteEvent
local pastaSucatas = workspace:WaitForChild("Sucatas")

local jogador = Players.LocalPlayer
local camera = workspace.CurrentCamera

-- ===== Borda pontilhada (só existe no cliente) =====
local TRACOS = 30
local GIRO = 0.35 -- rad/s (gira devagar)
local borda = Instance.new("Folder")
borda.Name = "BordaIma"
borda.Parent = camera
local tracos: { BasePart } = {}
for i = 1, TRACOS do
	local t = Instance.new("Part")
	t.Name = "TracoBordaIma_" .. i
	t.Anchored, t.CanCollide, t.CanQuery, t.CanTouch, t.CastShadow = true, false, false, false, false
	t.Material = Enum.Material.Neon
	t.Color = Config.Ima.CorCirculo
	t.Transparency = 1
	t.Size = Vector3.new(0.14, 0.05, 1)
	t.Parent = borda
	tracos[i] = t
end
local cfsTracos = table.create(TRACOS)

local function esconderBorda()
	for _, t in tracos do
		t.Transparency = 1
	end
end

-- ===== Estado =====
local imaVisivel = false
local ultimoEstadoEnviado = false
local ultimoPedido = 0
local centroAtual = Vector3.zero
local pedidosRecentes: { [Instance]: number } = {}

local function personagemOk(): (Model?, BasePart?, Humanoid?)
	local char = jogador.Character
	if not char then
		return nil, nil, nil
	end
	local raiz = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not raiz or not hum or hum.Health <= 0 then
		return nil, nil, nil
	end
	return char, raiz, hum
end

local raycastChao = RaycastParams.new()
raycastChao.FilterType = Enum.RaycastFilterType.Exclude

local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function enviarEstado()
	local ativo = imaVisivel
	if ativo ~= ultimoEstadoEnviado then
		ultimoEstadoEnviado = ativo
		EstadoIma:FireServer(ativo)
	end
end

-- ===== Loop por frame =====
RunService.RenderStepped:Connect(function()
	local char, raiz, _ = personagemOk()
	local nivel = Config.ima(jogador:GetAttribute("ImaId") :: string?)
	local raio = nivel.Raio
	imaVisivel = raiz ~= nil and Zonas.zonaEm((raiz :: BasePart).Position) ~= nil and not jogador:GetAttribute("NaOficina") and not jogador:GetAttribute("EmBatalha")

	if not imaVisivel or not raiz then
		esconderBorda()
		enviarEstado()
		if jogador:GetAttribute("CentroIma") ~= nil then
			jogador:SetAttribute("CentroIma", nil)
		end
		return
	end

	-- direção para onde o jogador olha (câmera no plano horizontal)
	local olhar = plano(camera.CFrame.LookVector)
	if olhar.Magnitude < 0.05 then
		olhar = plano(raiz.CFrame.LookVector)
	end
	olhar = olhar.Unit
	local alvo = raiz.Position + olhar * (raio + Config.Ima.DistanciaBorda)
	raycastChao.FilterDescendantsInstances = { char :: Model, borda, pastaSucatas, workspace:FindFirstChild("Companheiros") or borda }
	local hit = workspace:Raycast(alvo + Vector3.new(0, 8, 0), Vector3.new(0, -30, 0), raycastChao)
	local chaoY = hit and hit.Position.Y or (raiz.Position.Y - 3)
	centroAtual = Vector3.new(alvo.X, chaoY, alvo.Z)
	-- centro do círculo para outros scripts (a peça encontrada surge aqui)
	local publicado = jogador:GetAttribute("CentroIma") :: Vector3?
	if not publicado or (publicado - centroAtual).Magnitude > 0.3 then
		jogador:SetAttribute("CentroIma", centroAtual)
	end

	local ativo = true
	-- traços da borda: cada um tangente ao círculo, girando devagar
	local giro = os.clock() * GIRO
	local passo = math.pi * 2 / TRACOS
	local comp = raio * passo * 0.55 -- traço ocupa ~55% do espaço (o resto é o "pontilhado")
	local centro = centroAtual + Vector3.new(0, 0.1, 0)
	for i = 1, TRACOS do
		local a = giro + i * passo
		local pos = centro + Vector3.new(math.cos(a) * raio, 0, math.sin(a) * raio)
		local tangente = Vector3.new(-math.sin(a), 0, math.cos(a))
		cfsTracos[i] = CFrame.lookAt(pos, pos + tangente)
		local t = tracos[i]
		if t.Size.Z ~= comp then
			t.Size = Vector3.new(0.14, 0.05, comp)
		end
		t.Transparency = 0.15
	end
	workspace:BulkMoveTo(tracos, cfsTracos, Enum.BulkMoveMode.FireCFrameChanged)
	enviarEstado()

	-- pedidos de coleta
	if ativo and os.clock() - ultimoPedido >= Config.Ima.IntervaloPedido then
		ultimoPedido = os.clock()
		local agora = os.clock()
		local lista = {}
		for _, sucata in pastaSucatas:GetChildren() do
			if #lista >= Config.Ima.MaxPorPedido then
				break
			end
			if sucata:IsA("Model") and not sucata:GetAttribute("Puxada") then
				local quando = pedidosRecentes[sucata]
				if not quando or agora - quando > 0.6 then
					local pos = sucata:GetPivot().Position
					if (plano(pos) - plano(centroAtual)).Magnitude <= raio and math.abs(pos.Y - centroAtual.Y) < 8 then
						table.insert(lista, sucata)
						pedidosRecentes[sucata] = agora
					end
				end
			end
		end
		if #lista > 0 then
			PedirColeta:FireServer(centroAtual, lista)
		end
		for s, quando in pedidosRecentes do
			if agora - quando > 2 then
				pedidosRecentes[s] = nil
			end
		end
	end
end)

-- ===== Visual do ímã ativo em TODOS os jogadores (atributo replicado pelo servidor) =====
RunService.Heartbeat:Connect(function(dt)
	for _, p in Players:GetPlayers() do
		local char = p.Character
		local mochila = char and char:FindFirstChild("MochilaIma")
		local brilho = mochila and mochila:FindFirstChild("BrilhoIsca") :: BasePart?
		if brilho then
			local ativo = char:GetAttribute("ImaAtivo") == true
			local luz = brilho:FindFirstChildOfClass("PointLight")
			local alvoBrilho = ativo and (1.6 + math.sin(os.clock() * 12) * 0.6) or 0.6
			if luz then
				luz.Brightness += (alvoBrilho - luz.Brightness) * math.min(1, dt * 10)
				luz.Range = ativo and 9 or 6
			end
			brilho.Color = ativo and Color3.fromRGB(255, 70, 50) or Color3.fromRGB(255, 120, 90)
		end
	end
end)

SucataPuxada.OnClientEvent:Connect(function(sucata: Model?, quem: Player, duracao: number)
	AnimacaoSucata.puxar(sucata, quem, duracao)
end)
