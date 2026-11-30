--!strict
-- Animação do voo das sucatas até o ímã (GDD 4.3).
-- Fase 1 (arranque): a sucata treme e sobe um pouco, "sentindo" o ímã.
-- Fase 2 (voo): curva irregular que ACELERA perto do ímã, girando, com rastro, e encolhe ao chegar.
-- Chegada: faíscas e flash na isca, som metálico e um tranco leve na câmera (só para quem puxou).
-- É puramente visual: a sucata real é removida pelo servidor quando o voo acaba.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local AnimacaoSucata = {}

local jogadorLocal = Players.LocalPlayer
local rng = Random.new()

-- Sons de dinheiro do criador (pasta sounds/): 1 = grave, 2 = médio, 3 = agudo.
-- Sequência por jogador: 1º e 2º +$ = dinheiro1, 3º e 4º = dinheiro2, 5º = dinheiro3, e repete.
-- COLE AQUI os IDs depois de importar os .mp3 no Studio (Asset Manager > Import).
-- Enquanto um ID estiver vazio, toca o som provisório.
local SONS_DINHEIRO = {
	"rbxassetid://73051239189039", -- dinheiro1.mp3 (grave)
	"rbxassetid://87405308861605", -- dinheiro2.mp3 (médio)
	"rbxassetid://115058747694329", -- dinheiro3.mp3 (agudo)
}
local SOM_PROVISORIO = "rbxasset://sounds/electronicpingshort.wav"
-- ordem dos sons: grave 2x, médio 2x, agudo 1x, e repete
local SEQUENCIA = { 1, 1, 2, 2, 3 }
local contagemSom: { [Player]: number } = {}

local function somDaVez(jogador: Player): string
	local n = (contagemSom[jogador] or 0) + 1
	contagemSom[jogador] = n
	local degrau = SEQUENCIA[((n - 1) % #SEQUENCIA) + 1]
	local id = SONS_DINHEIRO[degrau]
	return id ~= "" and id or SOM_PROVISORIO
end

Players.PlayerRemoving:Connect(function(j)
	contagemSom[j] = nil
end)

local function pontaDe(jogador: Player): Attachment?
	local char = jogador.Character
	local mochila = char and char:FindFirstChild("MochilaIma")
	return mochila and mochila:FindFirstChild("PontaIma", true) :: Attachment?
end

local function faiscasDe(ponta: Attachment): ParticleEmitter
	local existente = ponta:FindFirstChild("FaiscasChegada")
	if existente then
		return existente :: ParticleEmitter
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "FaiscasChegada"
	pe.Enabled = false
	pe.Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 90, 50))
	pe.LightEmission = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
	pe.Lifetime = NumberRange.new(0.15, 0.35)
	pe.Speed = NumberRange.new(8, 16)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Drag = 6
	pe.Parent = ponta
	return pe
end

local function tocarSom(pai: Instance, jogador: Player)
	local s = Instance.new("Sound")
	s.Name = "SomChegadaSucata"
	s.SoundId = somDaVez(jogador)
	s.Volume = s.SoundId == SOM_PROVISORIO and 0.25 or 0.6
	s.PlaybackSpeed = s.SoundId == SOM_PROVISORIO and rng:NextNumber(0.8, 1.35) or 1 -- a altura vem do próprio som
	s.RollOffMaxDistance = 80
	s.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
	s.Parent = pai
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

-- tranco curto e decrescente na câmera (soma vários impactos sem acumular infinito)
local tranco = 0
RunService.RenderStepped:Connect(function(dt)
	local char = jogadorLocal.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if tranco > 0.001 then
		hum.CameraOffset = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), 0) * tranco
		tranco = math.max(0, tranco - dt * 0.9)
	elseif hum.CameraOffset ~= Vector3.zero then
		hum.CameraOffset = Vector3.zero
	end
end)

local function bezier(a: Vector3, b: Vector3, c: Vector3, t: number): Vector3
	local u = 1 - t
	return a * (u * u) + b * (2 * u * t) + c * (t * t)
end

local function adicionarRastro(modelo: Model): Trail?
	local base = modelo.PrimaryPart
	if not base then
		return nil
	end
	local a0 = Instance.new("Attachment")
	a0.Name = "RastroA"
	a0.Position = Vector3.new(0, 0.35, 0)
	a0.Parent = base
	local a1 = Instance.new("Attachment")
	a1.Name = "RastroB"
	a1.Position = Vector3.new(0, -0.35, 0)
	a1.Parent = base
	local tr = Instance.new("Trail")
	tr.Name = "RastroVoo"
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Lifetime = 0.18
	tr.LightEmission = 0.8
	tr.Color = ColorSequence.new(Color3.fromRGB(255, 120, 90), Color3.fromRGB(255, 230, 200))
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
	tr.Parent = base
	return tr
end

function AnimacaoSucata.puxar(modelo: Model?, jogador: Player, duracao: number)
	if not modelo or not modelo.Parent or not modelo.PrimaryPart then
		return
	end
	local inicio = modelo:GetPivot()
	local arranque = Config.Ima.TempoArranque
	local voo = math.max(0.2, duracao - arranque)
	-- desvio lateral e altura aleatórios = trajetórias levemente irregulares
	local lado = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1))
	lado = if lado.Magnitude > 0.01 then lado.Unit else Vector3.xAxis
	local desvio = lado * rng:NextNumber(1, 3.5) + Vector3.new(0, rng:NextNumber(2, 5), 0)
	local eixoGiro = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1))
	eixoGiro = if eixoGiro.Magnitude > 0.01 then eixoGiro.Unit else Vector3.yAxis
	local velGiro = rng:NextNumber(10, 20)
	local subida = inicio.Position + Vector3.new(0, 0.7, 0)
	local escalaInicial = modelo:GetScale()
	local rastro: Trail? = nil
	local t0 = os.clock()
	local ultimoAlvo = subida + Vector3.new(0, 4, 0)

	local con: RBXScriptConnection
	con = RunService.RenderStepped:Connect(function()
		if not modelo.Parent then
			con:Disconnect()
			return
		end
		local t = os.clock() - t0
		local ponta = pontaDe(jogador)
		if ponta then
			ultimoAlvo = ponta.WorldPosition
		end
		if t < arranque then
			-- arranque: sobe e treme cada vez mais forte
			local k = t / arranque
			local tremor = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-1, 1), rng:NextNumber(-1, 1)) * 0.12 * k
			modelo:PivotTo(CFrame.new(inicio.Position:Lerp(subida, k * k) + tremor) * inicio.Rotation)
			return
		end
		if not rastro then
			rastro = adicionarRastro(modelo)
		end
		local k = math.clamp((t - arranque) / voo, 0, 1)
		local e = k ^ 2.2 -- acelera conforme se aproxima do ímã
		local controle = (subida + ultimoAlvo) / 2 + desvio
		local pos = bezier(subida, controle, ultimoAlvo, e)
		local giro = CFrame.fromAxisAngle(eixoGiro, (t - arranque) * velGiro * (0.4 + e))
		modelo:PivotTo(CFrame.new(pos) * inicio.Rotation * giro)
		local escala = escalaInicial * (1 - 0.75 * e ^ 3)
		if math.abs(modelo:GetScale() - escala) > 0.01 then
			modelo:ScaleTo(math.max(0.05, escala))
		end
		if k >= 1 then
			con:Disconnect()
			for _, d in modelo:GetDescendants() do
				if d:IsA("BasePart") then
					d.LocalTransparencyModifier = 1
				elseif d:IsA("Trail") or d:IsA("Light") then
					d.Enabled = false
				end
			end
			if ponta then
				faiscasDe(ponta):Emit(rng:NextInteger(6, 10))
				tocarSom(ponta.Parent :: Instance, jogador)
				local brilho = ponta.Parent :: BasePart
				local luz = brilho:FindFirstChildOfClass("PointLight")
				if luz then
					luz.Brightness = 4
				end
			end
			if jogador == jogadorLocal then
				tranco = math.min(tranco + 0.06, 0.18)
			end
		end
	end)
end

return AnimacaoSucata
