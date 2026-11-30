--!strict
-- Surgimento e reposição de sucatas nas zonas de coleta (GDD 4.6).
-- A lógica de spawn é independente do visual: cada tipo tem uma função construtora.
-- Sucatas ficam em workspace.Sucatas. Atributos: Classe, Valor, ZonaId, Puxada (true quando reservada).

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Zonas = require(ReplicatedStorage.Shared.Zonas)

local Sucatas = {}

local rng = Random.new()
local pasta: Folder
local pastaGrandes: Folder
local contagem: { [string]: number } = {}
local contagemGrandes: { [string]: number } = {}

local METAIS = {
	Color3.fromRGB(150, 156, 166),
	Color3.fromRGB(122, 128, 138),
	Color3.fromRGB(160, 92, 60),
	Color3.fromRGB(176, 170, 160),
	Color3.fromRGB(110, 140, 170),
	Color3.fromRGB(140, 86, 62),
}
local COR_INCOMUM = Color3.fromRGB(90, 200, 255)

local function peca(modelo: Model, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, forma: Enum.PartType?, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = nome
	p.Size = tamanho
	p.CFrame = cf
	p.Color = cor
	p.Material = material or Enum.Material.SmoothPlastic
	if forma then
		p.Shape = forma
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Parent = modelo
	return p
end

local DEITADO = CFrame.Angles(0, 0, math.rad(90)) -- cilindro com eixo vertical

-- Cada construtor monta a peça centrada na origem e devolve a altura (para apoiar no chão).
local Construtores: { [string]: (Model, Color3) -> number } = {
	Engrenagem = function(m, cor)
		peca(m, "DiscoEngrenagem", Vector3.new(0.35, 1.9, 1.9), DEITADO, cor, Enum.PartType.Cylinder, Enum.Material.Metal)
		peca(m, "EixoEngrenagem", Vector3.new(0.45, 0.55, 0.55), DEITADO, Color3.fromRGB(60, 60, 66), Enum.PartType.Cylinder)
		for i = 0, 7 do
			local a = i * math.pi / 4
			peca(m, "Dente_" .. (i + 1), Vector3.new(0.4, 0.35, 0.4), CFrame.new(math.cos(a) * 1.0, 0, math.sin(a) * 1.0) * CFrame.Angles(0, -a, 0), cor, nil, Enum.Material.Metal)
		end
		return 0.4
	end,
	Cano = function(m, cor)
		peca(m, "TuboCano", Vector3.new(2.6, 0.6, 0.6), CFrame.new(), cor, Enum.PartType.Cylinder, Enum.Material.Metal)
		peca(m, "FlangeCano_A", Vector3.new(0.18, 0.85, 0.85), CFrame.new(1.25, 0, 0), Color3.fromRGB(90, 94, 104), Enum.PartType.Cylinder)
		peca(m, "FlangeCano_B", Vector3.new(0.18, 0.85, 0.85), CFrame.new(-1.25, 0, 0), Color3.fromRGB(90, 94, 104), Enum.PartType.Cylinder)
		return 0.85
	end,
	Chapa = function(m, cor)
		peca(m, "PlacaChapa", Vector3.new(2.0, 0.2, 1.5), CFrame.new(), cor, nil, Enum.Material.Metal)
		peca(m, "DobraChapa", Vector3.new(2.0, 0.2, 0.45), CFrame.new(0, 0.18, 0.88) * CFrame.Angles(math.rad(35), 0, 0), cor, nil, Enum.Material.Metal)
		peca(m, "FerrugemChapa", Vector3.new(0.8, 0.05, 0.6), CFrame.new(-0.4, 0.12, -0.2), Color3.fromRGB(150, 82, 52))
		return 0.3
	end,
	Parafuso = function(m, cor)
		peca(m, "CorpoParafuso", Vector3.new(1.4, 0.38, 0.38), CFrame.new(0.2, 0, 0), cor, Enum.PartType.Cylinder, Enum.Material.Metal)
		peca(m, "CabecaParafuso", Vector3.new(0.3, 0.75, 0.75), CFrame.new(-0.6, 0, 0), Color3.fromRGB(176, 170, 160), Enum.PartType.Cylinder, Enum.Material.Metal)
		for k = 0, 3 do
			peca(m, "Rosca_" .. (k + 1), Vector3.new(0.08, 0.44, 0.44), CFrame.new(0.15 + k * 0.25, 0, 0), Color3.fromRGB(90, 94, 104), Enum.PartType.Cylinder)
		end
		return 0.75
	end,
	Lata = function(m, cor)
		peca(m, "CorpoLata", Vector3.new(1.1, 0.75, 0.75), DEITADO, cor, Enum.PartType.Cylinder)
		peca(m, "TampaLata", Vector3.new(0.1, 0.78, 0.78), CFrame.new(0, 0.55, 0) * DEITADO, Color3.fromRGB(190, 195, 205), Enum.PartType.Cylinder, Enum.Material.Metal)
		peca(m, "RotuloLata", Vector3.new(0.5, 0.77, 0.77), DEITADO, Color3.fromRGB(214, 58, 46), Enum.PartType.Cylinder)
		return 1.1
	end,
	Mola = function(m, cor)
		for k = 0, 4 do
			peca(m, "EspiraMola_" .. (k + 1), Vector3.new(0.12, 0.8, 0.8), CFrame.new(0, -0.5 + k * 0.25, 0) * DEITADO * CFrame.Angles(math.rad(10), 0, 0), cor, Enum.PartType.Cylinder, Enum.Material.Metal)
		end
		peca(m, "NucleoMola", Vector3.new(1.2, 0.3, 0.3), DEITADO, Color3.fromRGB(60, 60, 66), Enum.PartType.Cylinder)
		return 1.2
	end,
}

local function sortearClasse(): string
	local total = 0
	for _, c in Config.Sucata.Classes do
		total += c.Peso
	end
	local r = rng:NextNumber(0, total)
	for nome, c in Config.Sucata.Classes do
		r -= c.Peso
		if r <= 0 then
			return nome
		end
	end
	return "Comum"
end

local function criarSucata(classeForcada: string?): (Model, number)
	local tipo = Config.Sucata.Tipos[rng:NextInteger(1, #Config.Sucata.Tipos)]
	local classe = classeForcada or sortearClasse()
	local dados = Config.Sucata.Classes[classe]
	local modelo = Instance.new("Model")
	modelo.Name = "Sucata_" .. tipo
	local cor = METAIS[rng:NextInteger(1, #METAIS)]
	local altura = Construtores[tipo](modelo, cor)
	if classe ~= "Comum" then
		-- sucata incomum: brilho azulado para se destacar (GDD 4.3 / 15.1)
		for _, p in modelo:GetChildren() do
			if p:IsA("BasePart") then
				p.Color = p.Color:Lerp(COR_INCOMUM, 0.55)
			end
		end
		local luz = Instance.new("PointLight")
		luz.Name = "BrilhoRaridade"
		luz.Color = COR_INCOMUM
		luz.Range = 7
		luz.Brightness = 1.2
		luz.Parent = modelo:FindFirstChildWhichIsA("BasePart")
	end
	modelo.PrimaryPart = modelo:FindFirstChildWhichIsA("BasePart")
	modelo.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	modelo:SetAttribute("Classe", classe)
	modelo:SetAttribute("Valor", rng:NextInteger(dados.Min, dados.Max))
	return modelo, altura
end

-- Procura um ponto de chão livre dentro da zona (evita carros, montes, pedras).
local function pontoValido(volume: BasePart): Vector3?
	local raio = (volume:GetAttribute("RaioSpawn") :: number?) or 60
	local centro = volume.Position
	local topo = centro.Y + volume.Size.Y / 2
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { pasta }
	for _ = 1, 15 do
		local ang = rng:NextNumber(0, math.pi * 2)
		local dist = math.sqrt(rng:NextNumber()) * raio
		local origem = Vector3.new(centro.X + math.cos(ang) * dist, topo, centro.Z + math.sin(ang) * dist)
		local hit = workspace:Raycast(origem, Vector3.new(0, -volume.Size.Y - 10, 0), params)
		if hit then
			local inst = hit.Instance
			local ehChao = inst.Name == "Areia" or (inst.Parent ~= nil and inst.Parent.Name == "Piso")
			if ehChao and Zonas.pontoDentro(volume, hit.Position + Vector3.new(0, 1, 0)) then
				return hit.Position
			end
		end
	end
	return nil
end

local function spawnar(volume: BasePart)
	local zonaId = (volume:GetAttribute("ZonaId") :: string?) or volume.Name
	local pos = pontoValido(volume)
	if not pos then
		return
	end
	local modelo, altura = criarSucata()
	modelo:SetAttribute("ZonaId", zonaId)
	-- zonas mais longe: sucata vale mais
	local cfgZona = Config.Zonas[zonaId]
	local mult = cfgZona and cfgZona.MultValor or 1
	modelo:SetAttribute("Valor", math.floor(((modelo:GetAttribute("Valor") :: number?) or 1) * mult))
	local giro = CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), rng:NextNumber(0, math.pi * 2), math.rad(rng:NextNumber(-12, 12)))
	modelo:PivotTo(CFrame.new(pos + Vector3.new(0, altura / 2 - 0.05, 0)) * giro)
	modelo.Parent = pasta
	contagem[zonaId] = (contagem[zonaId] or 0) + 1
end

local function preencher(volume: BasePart)
	local zonaId = (volume:GetAttribute("ZonaId") :: string?) or volume.Name
	local cfg = Config.Zonas[zonaId]
	local maximo = cfg and cfg.MaxSucatas or 30
	local faltam = maximo - (contagem[zonaId] or 0)
	for _ = 1, faltam do
		spawnar(volume)
	end
end

-- Chamado pela Coleta quando uma sucata termina de voar. Destrói e agenda reposição.
function Sucatas.removerColetada(modelo: Model)
	local zonaId = modelo:GetAttribute("ZonaId") :: string?
	local extra = modelo:GetAttribute("Extra") == true
	modelo:Destroy()
	if not zonaId or extra then
		return -- pedaços de sucata grande não contam no limite da zona (não repõem)
	end
	contagem[zonaId] = math.max(0, (contagem[zonaId] or 1) - 1)
	local t = Config.Sucata.TempoReposicao
	task.delay(rng:NextNumber(t[1], t[2]), function()
		for _, volume in CollectionService:GetTagged(Zonas.TAG) do
			if volume:IsA("BasePart") and volume:GetAttribute("ZonaId") == zonaId then
				spawnar(volume)
			end
		end
	end)
end


-- ===================================================================
-- TONÉIS (o robô companheiro quebra a socos; as sucatas de dentro voam até o dono)
-- ===================================================================
local VERTICAL = CFrame.Angles(0, 0, math.rad(90)) -- cilindro de pé

-- tonel metálico: corpo, 3 aros, tampa com bocal, amassado e manchas de ferrugem (cores do tipo)
local function construirTonel(m: Model, t: any)
	local alt, raio = 4.4, 1.95 -- ~30% maior que o primeiro tonel
	local k = alt / 3.4 -- escala dos detalhes
	peca(m, "CorpoTonel", Vector3.new(alt, raio * 2, raio * 2), CFrame.new(0, alt / 2, 0) * VERTICAL, t.Cor, Enum.PartType.Cylinder, Enum.Material.Metal)
	for i, y in { 0.45, alt / 2, alt - 0.45 } do
		peca(m, "AroTonel_" .. i, Vector3.new(0.28, raio * 2 + 0.16, raio * 2 + 0.16), CFrame.new(0, y, 0) * VERTICAL, t.CorAro, Enum.PartType.Cylinder, Enum.Material.Metal)
	end
	peca(m, "TampaTonel", Vector3.new(0.14, raio * 2 - 0.12, raio * 2 - 0.12), CFrame.new(0, alt + 0.06, 0) * VERTICAL, t.CorAro, Enum.PartType.Cylinder, Enum.Material.Metal)
	peca(m, "BocalTonel", Vector3.new(0.26, 0.52, 0.52), CFrame.new(0.85, alt + 0.18, 0.45) * VERTICAL, Color3.fromRGB(60, 60, 66), Enum.PartType.Cylinder, Enum.Material.Metal)
	-- manchas de ferrugem coladas na lateral
	for i, a in { 0.6, 2.3, 4.1 } do
		local h = (0.8 + i * 0.7) * k
		peca(m, "FerrugemTonel_" .. i, Vector3.new(0.08, (0.7 + i * 0.15) * k, 0.9 * k), CFrame.Angles(0, a, 0) * CFrame.new(raio + 0.01, h, 0), t.CorFerrugem)
	end
	-- amassado (placa afundada num ângulo)
	peca(m, "AmassadoTonel", Vector3.new(0.12, 0.9 * k, 1.1 * k), CFrame.Angles(0, 3.3, 0) * CFrame.new(raio - 0.08, 1.4 * k, 0) * CFrame.Angles(0, 0, math.rad(12)), t.CorAro)
	-- tonel especial: faixa de luz no meio
	if t.Brilho then
		local faixa = peca(m, "FaixaBrilhoTonel", Vector3.new(0.5, raio * 2 + 0.06, raio * 2 + 0.06), CFrame.new(0, alt * 0.72, 0) * VERTICAL, t.Brilho, Enum.PartType.Cylinder, Enum.Material.Neon)
		local luz = Instance.new("PointLight")
		luz.Color = t.Brilho
		luz.Range = 12
		luz.Brightness = 1.4
		luz.Parent = faixa
	end
end

local function sortearTonel(zonaId: string): any?
	local lista = Config.Toneis[zonaId]
	if not lista or #lista == 0 then
		return nil
	end
	local total = 0
	for _, t in lista do
		total += t.Peso
	end
	local x = rng:NextNumber(0, total)
	for _, t in lista do
		x -= t.Peso
		if x <= 0 then
			return t
		end
	end
	return lista[1]
end

local function tonelPorNome(zonaId: string?, nome: string?): any?
	for _, t in (zonaId and Config.Toneis[zonaId]) or {} do
		if t.Nome == nome then
			return t
		end
	end
	return nil
end

local function spawnarGrande(volume: BasePart)
	local zonaId = (volume:GetAttribute("ZonaId") :: string?) or volume.Name
	local tipo = sortearTonel(zonaId)
	local pos = tipo and pontoValido(volume)
	if not tipo or not pos then
		return
	end
	local m = Instance.new("Model")
	m.Name = tipo.Nome
	construirTonel(m, tipo)
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			p.CanCollide = p.Name == "CorpoTonel" -- o jogador esbarra no tonel
			p.CanQuery = p.Name == "CorpoTonel"
		end
	end
	-- o corpo é um cilindro girado (em pé): o pivô do modelo fica no CHÃO, sem rotação
	local corpo = m:FindFirstChild("CorpoTonel") :: BasePart
	corpo.PivotOffset = corpo.CFrame:ToObjectSpace(CFrame.new())
	m.PrimaryPart = corpo
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Grande", true)
	m:SetAttribute("Tipo", tipo.Nome)
	m:SetAttribute("Vida", tipo.Vida)
	m:SetAttribute("VidaMax", tipo.Vida)
	m:SetAttribute("ForcaMin", tipo.ForcaMin)
	m:SetAttribute("Dinheiro", tipo.Dinheiro)
	m:SetAttribute("ZonaId", zonaId)
	-- pivô no chão (centro da base), girado ao acaso e um pouquinho torto
	m:PivotTo(CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), 0, math.rad(rng:NextNumber(-3, 3))))
	m.Parent = pastaGrandes
	contagemGrandes[zonaId] = (contagemGrandes[zonaId] or 0) + 1
end

local function volumeDaZona(zonaId: string): BasePart?
	for _, volume in CollectionService:GetTagged(Zonas.TAG) do
		if volume:IsA("BasePart") and ((volume:GetAttribute("ZonaId") :: string?) or volume.Name) == zonaId then
			return volume
		end
	end
	return nil
end

-- Quebra um tonel: as sucatas de dentro saltam em volta (quem chama manda elas voarem até o dono)
-- e um tonel novo é agendado. Devolve as sucatas criadas.
function Sucatas.quebrarGrande(modelo: Model): { Model }
	local zonaId = modelo:GetAttribute("ZonaId") :: string?
	local tipo = tonelPorNome(zonaId, modelo:GetAttribute("Tipo") :: string?)
	local centro = modelo:GetPivot().Position
	modelo:Destroy()
	local criadas = {}
	if tipo then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { pasta, pastaGrandes }
		for i = 1, tipo.Pedacos do
			local ang = (i / tipo.Pedacos) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local dist = rng:NextNumber(2.7, 4.8)
			local origem = centro + Vector3.new(math.cos(ang) * dist, 8, math.sin(ang) * dist)
			local hit = workspace:Raycast(origem, Vector3.new(0, -20, 0), params)
			local chao = hit and hit.Position or Vector3.new(origem.X, centro.Y, origem.Z)
			local classe = rng:NextNumber() < tipo.ChanceIncomum and "Incomum" or "Comum"
			local s, altura = criarSucata(classe)
			s:SetAttribute("ZonaId", zonaId)
			s:SetAttribute("Extra", true)
			-- o dinheiro do tonel é fixo: dividido entre as sucatas (a primeira leva o resto da divisão)
			local parte = math.floor(tipo.Dinheiro / tipo.Pedacos)
			s:SetAttribute("Valor", parte + (i == 1 and tipo.Dinheiro - parte * tipo.Pedacos or 0))
			s:PivotTo(CFrame.new(chao + Vector3.new(0, altura / 2 - 0.05, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
			s.Parent = pasta
			table.insert(criadas, s)
		end
	end
	if zonaId then
		contagemGrandes[zonaId] = math.max(0, (contagemGrandes[zonaId] or 1) - 1)
		local t = Config.SucataGrande.TempoReposicao
		task.delay(rng:NextNumber(t[1], t[2]), function()
			local v = volumeDaZona(zonaId)
			if v then
				spawnarGrande(v)
			end
		end)
	end
	return criadas
end

function Sucatas.pastaGrandes(): Folder
	return pastaGrandes
end

function Sucatas.pasta(): Folder
	return pasta
end

function Sucatas.iniciar()
	pasta = Instance.new("Folder")
	pasta.Name = "Sucatas"
	pasta.Parent = workspace
	pastaGrandes = Instance.new("Folder")
	pastaGrandes.Name = "SucatasGrandes"
	pastaGrandes.Parent = workspace
	for _, volume in CollectionService:GetTagged(Zonas.TAG) do
		if volume:IsA("BasePart") then
			-- grandes primeiro (as pequenas não nascem em cima delas: o raio de chão bate na grande)
			local zonaId = (volume:GetAttribute("ZonaId") :: string?) or volume.Name
			local cfg = Config.Zonas[zonaId]
			for _ = 1, (cfg and cfg.MaxGrandes or 0) do
				spawnarGrande(volume)
			end
			preencher(volume)
		end
	end
end

return Sucatas
