--!strict
-- Acompanha em que área cada jogador está (HUB, zonas) e registra descobertas (GDD 9.1).
-- Atributos no Player (lidos pelo HUD): AreaId, AreaNome, AreaNumero ("" fora de áreas = corredor).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Zonas = require(ReplicatedStorage.Shared.Zonas)
local Dados = require(script.Parent.Dados)

local Areas = {}

local INTERVALO = 0.25

local function atualizar(j: Player)
	local char = j.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not raiz then
		return
	end
	local volume = Zonas.areaEm(raiz.Position)
	-- zona trancada: devolve o jogador para fora do portão dela
	local zonaId = volume and volume:GetAttribute("ZonaId") :: string?
	local perfilZ = Dados.obter(j)
	if zonaId and perfilZ and not perfilZ.ZonasDesbloqueadas[zonaId] then
		local CS = game:GetService("CollectionService")
		for _, b in CS:GetTagged("PortaoZona") do
			if b:IsA("BasePart") and b:GetAttribute("ZonaId") == zonaId then
				local fora = (b:GetAttribute("Fora") :: Vector3?) or (b.Position - Vector3.new(0, 0, 10))
				char:PivotTo(CFrame.new(fora + Vector3.new(0, 4, 0)))
				Dados.notificar(j, "Evento", { Icone = "🔒", Titulo = "Zona trancada! Libere no portão.", Duracao = 3 })
				return
			end
		end
	end
	local id = volume and (volume:GetAttribute("AreaId") :: string?) or ""
	if j:GetAttribute("AreaId") == id then
		return
	end
	j:SetAttribute("AreaId", id)
	j:SetAttribute("AreaNome", volume and (volume:GetAttribute("Nome") :: string?) or "")
	j:SetAttribute("AreaNumero", volume and (volume:GetAttribute("Numero") :: number?) or 0)
	if volume and volume:GetAttribute("Descobrivel") ~= false then
		local perfil = Dados.obter(j)
		if perfil and not perfil.Descobertas[id] then
			perfil.Descobertas[id] = true
			Dados.adicionarXP(j, Config.Progressao.XPDescobrirArea)
		end
	end
end

-- Teleporte: HUB ou zona múltipla de 5 já liberada. Cai no chão perto do centro da área.
local ultimoTp: { [Player]: number } = {}
local function teleportar(j: Player, areaId: any)
	if type(areaId) ~= "string" or j:GetAttribute("EmBatalha") or j:GetAttribute("NaOficina") then
		return
	end
	if ultimoTp[j] and os.clock() - ultimoTp[j] < 2 then
		return
	end
	local perfil = Dados.obter(j)
	if not perfil then
		return
	end
	if areaId ~= "HUB" then
		local regiao
		for _, r in Config.Regioes do
			if r.Id == areaId then
				regiao = r
			end
		end
		if not regiao or not Config.temTeleporte(regiao.Numero) or not perfil.ZonasDesbloqueadas[areaId] then
			return
		end
	end
	local CS = game:GetService("CollectionService")
	local volume: BasePart?
	for _, v in CS:GetTagged(Zonas.TAG_AREA) do
		if v:IsA("BasePart") and v:GetAttribute("AreaId") == areaId then
			volume = v
		end
	end
	local char = j.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not raiz then
		return
	end
	local alvo: Vector3?
	if areaId == "HUB" then
		local spawn = workspace:FindFirstChildWhichIsA("SpawnLocation", true)
		if spawn then
			alvo = spawn.Position + Vector3.new(0, spawn.Size.Y / 2 + 3.5, 0)
		end
	end
	if not alvo and volume then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { char, volume }
		local topo = volume.Position + Vector3.new(0, volume.Size.Y / 2 + 40, 0)
		local hit = workspace:Raycast(topo, Vector3.new(0, -400, 0), params)
		alvo = (hit and hit.Position or volume.Position) + Vector3.new(0, 3.5, 0)
	end
	if not alvo then
		return
	end
	ultimoTp[j] = os.clock()
	char:PivotTo(CFrame.new(alvo :: Vector3))
end

function Areas.iniciar()
	local Remotos = require(script.Parent.Remotos)
	Remotos.Teleportar.OnServerEvent:Connect(teleportar)
	Players.PlayerRemoving:Connect(function(j)
		ultimoTp[j] = nil
	end)
	task.spawn(function()
		while true do
			for _, j in Players:GetPlayers() do
				atualizar(j)
			end
			task.wait(INTERVALO)
		end
	end)
end

return Areas
