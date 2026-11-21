--!strict
-- Portões das zonas (Parts com a tag "PortaoZona", atributo ZonaId).
-- • Zona liberada: a barreira de energia some e deixa passar (só neste cliente: o personagem é
--   simulado aqui, então CanCollide local basta). O servidor também devolve quem entrar trancado.
-- • Zona trancada: barreira ligada e o "E" mostra o preço para liberar.

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Estado = require(script.Parent:WaitForChild("Interface"):WaitForChild("Estado"))

local _ = Players.LocalPlayer

local function regiao(id: string?): any
	for _, r in Config.Regioes do
		if r.Id == id then
			return r
		end
	end
	return nil
end

local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

-- texto na própria barreira (frente e verso): nome pequeno em cima, preço grande e verde embaixo
local function textoBarreira(b: BasePart, r: any)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local nome = "TextoPortao" .. face.Name
		local g = b:FindFirstChild(nome) :: SurfaceGui?
		if not g then
			local novo = Instance.new("SurfaceGui")
			novo.Name = nome
			novo.Face = face
			novo.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			novo.PixelsPerStud = 24
			novo.LightInfluence = 0
			novo.AlwaysOnTop = false
			novo.Parent = b
			local function rotulo(n: string, y: number, h: number, cor: Color3, contorno: number): TextLabel
				local t = Instance.new("TextLabel")
				t.Name = n
				t.AnchorPoint = Vector2.new(0.5, 0)
				t.Position = UDim2.fromScale(0.5, y)
				t.Size = UDim2.fromScale(0.8, h)
				t.BackgroundTransparency = 1
				t.FontFace = FONTE
				t.TextScaled = true
				t.TextColor3 = cor
				t.Parent = novo
				local st = Instance.new("UIStroke")
				st.Thickness = contorno
				st.Color = Color3.fromRGB(20, 24, 30)
				st.Parent = t
				return t
			end
			-- preço BEM grande e o nome logo abaixo
			rotulo("Preco", 0.22, 0.4, Color3.fromRGB(110, 240, 90), 5)
			rotulo("Nome", 0.64, 0.12, Color3.new(1, 1, 1), 2.5)
			g = novo
		end
		local gg = g :: SurfaceGui
		;(gg:FindFirstChild("Nome") :: TextLabel).Text = r.Nome
		;(gg:FindFirstChild("Preco") :: TextLabel).Text = Config.dinheiro(r.Custo)
	end
end

local function atualizar(b: Instance)
	if not b:IsA("BasePart") then
		return
	end
	local id = b:GetAttribute("ZonaId") :: string?
	local liberada = Estado.dados ~= nil and Estado.dados.ZonasDesbloqueadas ~= nil and Estado.dados.ZonasDesbloqueadas[id or ""] == true
	b.CanCollide = not liberada
	b.LocalTransparencyModifier = liberada and 1 or 0
	-- barreira um pouco mais escura: véu azul-escuro 80% transparente por dentro do campo de força
	local veu = b:FindFirstChild("VeuBarreira") :: BasePart?
	if not veu then
		local v = Instance.new("Part")
		v.Name = "VeuBarreira"
		v.Anchored = true
		v.CanCollide = false
		v.CanQuery = false
		v.CanTouch = false
		v.CastShadow = false
		v.Material = Enum.Material.SmoothPlastic
		v.Color = Color3.fromRGB(10, 32, 64)
		v.Transparency = 0.8
		v.Size = b.Size * Vector3.new(0.995, 0.995, 0.5)
		v.CFrame = b.CFrame
		v.Parent = b
		veu = v
	end
	;(veu :: BasePart).LocalTransparencyModifier = liberada and 1 or 0
	local r = regiao(id)
	if r then
		textoBarreira(b, r)
	end
	for _, g in b:GetChildren() do
		if g:IsA("SurfaceGui") then
			g.Enabled = not liberada
		end
	end
	local pr = b:FindFirstChild("PromptPortao") :: ProximityPrompt?
	if pr then
		pr.Enabled = not liberada
		if r then
			pr.ObjectText = r.Nome
			pr.ActionText = "Liberar " .. Config.dinheiro(r.Custo)
		end
	end
end

local function todos()
	for _, b in CollectionService:GetTagged("PortaoZona") do
		atualizar(b)
	end
end

CollectionService:GetInstanceAddedSignal("PortaoZona"):Connect(function(b)
	task.defer(atualizar, b)
end)
Estado.alterado.Event:Connect(todos)
ProximityPromptService.PromptShown:Connect(function(pr)
	if pr.Name == "PromptPortao" and pr.Parent then
		atualizar(pr.Parent)
	end
end)
todos()
