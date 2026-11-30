--!strict
-- Modelo da mochila-ímã (usado pelo servidor no personagem e pelas telas para a prévia 3D).
-- Formato (desenho do criador): tubo sai do topo da mochila, sobe num ARCO liso por cima da cabeça e
-- desce na frente do rosto, onde fica o ímã em ferradura com a ABERTURA virada para a frente.
-- Entre as pontas fica o Attachment "PontaIma" (alvo do voo das sucatas).

local Config = require(script.Parent.Config)

local ModeloIma = {}

local METAL_ESCURO = Color3.fromRGB(88, 94, 106)

local function criarPeca(modelo: Model, nome: string, tamanho: Vector3, cf: CFrame, cor: Color3, forma: Enum.PartType?, material: Enum.Material?): Part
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
	p.Anchored = false
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Parent = modelo
	return p
end

local function bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local u = 1 - t
	return p0 * (u * u * u) + p1 * (3 * u * u * t) + p2 * (3 * u * t * t) + p3 * (t * t * t)
end

-- monta o modelo no espaço de "base" (CFrame do tronco); troncoTam = tamanho do tronco
function ModeloIma.construir(imaId: string?, base: CFrame, troncoTam: Vector3): Model
	local def = Config.ima(imaId)
	local V = def.Visual
	local e = V.Escala or 1

	local modelo = Instance.new("Model")
	modelo.Name = "MochilaIma"
	modelo:SetAttribute("ImaId", def.Id)

	local costas = troncoTam.Z / 2 -- +Z local = costas do personagem
	local function L(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end

	-- ===== Corpo da mochila =====
	local zm = costas + 0.48
	local mat = V.Material or Enum.Material.SmoothPlastic
	criarPeca(modelo, "CorpoMochila", Vector3.new(1.75, 1.95, 0.95), L(0, 0.05, zm), V.Corpo, nil, mat)
	criarPeca(modelo, "TampaMochila", Vector3.new(1.9, 0.35, 1.05), L(0, 1.05, zm), V.Tampa, nil, mat)
	criarPeca(modelo, "BaseMochila", Vector3.new(1.85, 0.3, 1.0), L(0, -0.95, zm), V.Tampa, nil, mat)
	criarPeca(modelo, "BolsoTraseiro", Vector3.new(1.2, 0.9, 0.3), L(0, -0.35, zm + 0.6), V.Tampa, nil, mat)
	criarPeca(modelo, "FaixaBolso", Vector3.new(1.25, 0.14, 0.34), L(0, 0.05, zm + 0.6), V.Detalhe)
	for _, lado in { -1, 1 } do
		local nomeLado = lado < 0 and "Esq" or "Dir"
		criarPeca(modelo, "QuinaMochila_" .. nomeLado, Vector3.new(0.2, 1.95, 0.2), L(lado * 0.9, 0.05, zm + 0.45), V.Detalhe)
		criarPeca(modelo, "AlcaPeito_" .. nomeLado, Vector3.new(0.3, 1.5, 0.12), L(lado * 0.5, 0.05, -costas - 0.04), V.Tampa)
		criarPeca(modelo, "AlcaOmbro_" .. nomeLado, Vector3.new(0.3, 0.12, troncoTam.Z + 0.2), L(lado * 0.5, troncoTam.Y / 2 + 0.04, 0), V.Tampa)
		criarPeca(modelo, "FivelaAlca_" .. nomeLado, Vector3.new(0.38, 0.22, 0.16), L(lado * 0.5, -0.3, -costas - 0.08), V.Detalhe)
		if not V.Remendos then
			criarPeca(modelo, "CilindroLateral_" .. nomeLado, Vector3.new(1.3, 0.42, 0.42), L(lado * 1.0, -0.2, zm) * CFrame.Angles(0, 0, math.rad(90)), METAL_ESCURO, Enum.PartType.Cylinder)
		end
	end
	if V.Remendos then
		-- mochila velha: remendos de pano e uma costura
		criarPeca(modelo, "RemendoMochila_1", Vector3.new(0.55, 0.5, 0.05), L(-0.45, 0.45, zm + 0.48) * CFrame.Angles(0, 0, math.rad(12)), Color3.fromRGB(150, 120, 80), nil, Enum.Material.Fabric)
		criarPeca(modelo, "RemendoMochila_2", Vector3.new(0.4, 0.4, 0.05), L(0.5, -0.6, zm + 0.48) * CFrame.Angles(0, 0, math.rad(-20)), Color3.fromRGB(90, 110, 70), nil, Enum.Material.Fabric)
		criarPeca(modelo, "CosturaMochila", Vector3.new(0.06, 1.4, 0.06), L(0.1, 0.1, zm + 0.49), Color3.fromRGB(70, 50, 34))
	else
		local luz = criarPeca(modelo, "LuzStatus", Vector3.new(0.3, 0.3, 0.1), L(0.55, 0.65, zm + 0.5), V.Brilho or Color3.fromRGB(90, 255, 140), nil, Enum.Material.Neon)
		luz.CastShadow = false
	end
	if V.Listras then
		for k = -1, 1 do
			criarPeca(modelo, "ListraPerigo_" .. (k + 2), Vector3.new(0.18, 1.2, 0.05), L(k * 0.45, -0.1, zm + 0.48) * CFrame.Angles(0, 0, math.rad(30)), V.Detalhe)
		end
	end

	-- ===== Tubo em ARCO (sobe, passa por cima da cabeça e desce na frente do rosto) =====
	local p0 = Vector3.new(0, 1.2, zm + 0.05)
	-- (desenho do criador) o ímã fica ALTO, na frente e acima da cabeça; o tubo chega reto por trás dele
	local p1 = Vector3.new(0, 4.9, zm + 0.2)
	local p2 = Vector3.new(0, 4.75, -0.9)
	local p3 = Vector3.new(0, 4.55, -1.85)
	criarPeca(modelo, "BobinaBase", Vector3.new(0.7, 0.85, 0.85), L(p0.X, p0.Y + 0.15, p0.Z) * CFrame.Angles(0, 0, math.rad(90)), V.Detalhe, Enum.PartType.Cylinder)
	local segmentos = 14
	for i = 0, segmentos - 1 do
		local a = bezier(p0, p1, p2, p3, i / segmentos)
		local b = bezier(p0, p1, p2, p3, (i + 1) / segmentos)
		local espessura = (0.4 + (0.26 - 0.4) * (i / segmentos)) * math.min(e, 1.1)
		local meio = (a + b) / 2
		local cf = base * CFrame.lookAt(meio, b) * CFrame.Angles(0, math.rad(90), 0)
		local idx = string.format("%02d", i + 1)
		criarPeca(modelo, "Tubo_" .. idx, Vector3.new((b - a).Magnitude + 0.06, espessura, espessura), cf, V.Tubo, Enum.PartType.Cylinder, Enum.Material.Metal)
		if V.Bobinas and i % 3 == 1 then
			criarPeca(modelo, "BobinaCobre_" .. idx, Vector3.new(0.18, espessura * 1.5, espessura * 1.5), cf, Color3.fromRGB(205, 120, 70), Enum.PartType.Cylinder, Enum.Material.Metal)
		end
	end

	-- ===== Ímã em ferradura com a abertura para a FRENTE =====
	-- frame do ímã: centrado no fim do tubo; -Z = frente do personagem
	local im = base * CFrame.new(p3)
	local larg = 0.42 * e -- espessura dos braços
	local abertura = 0.5 * e -- meia distância entre os braços (cima/baixo)
	local comp = 0.95 * e -- comprimento dos braços para a frente
	criarPeca(modelo, "ArcoIma", Vector3.new(0.5 * e, 2 * abertura + larg, larg), im * CFrame.new(0, 0, 0.1), V.Ima)
	for _, lado in { 1, -1 } do
		local nome = lado > 0 and "Cima" or "Baixo"
		criarPeca(modelo, "BracoIma_" .. nome, Vector3.new(0.5 * e, larg, comp), im * CFrame.new(0, lado * abertura, -comp / 2 + 0.1), V.Ima)
		criarPeca(modelo, "PontaIma_" .. nome, Vector3.new(0.52 * e, larg + 0.02, 0.32 * e), im * CFrame.new(0, lado * abertura, -comp + 0.02), V.Pontas, nil, Enum.Material.Metal)
	end
	local brilho = criarPeca(modelo, "BrilhoIsca", Vector3.new(0.34, 0.34, 0.34) * e, im * CFrame.new(0, 0, -comp + 0.1), V.Brilho or Color3.fromRGB(255, 120, 90), Enum.PartType.Ball, Enum.Material.Neon)
	brilho.CastShadow = false
	local luzIsca = Instance.new("PointLight")
	luzIsca.Name = "LuzIsca"
	luzIsca.Color = V.Brilho or Color3.fromRGB(255, 120, 90)
	luzIsca.Range = 6 * e
	luzIsca.Brightness = V.Brilho and 1.2 or 0.6
	luzIsca.Shadows = false
	luzIsca.Parent = brilho
	if V.Aneis then
		for k = 1, 2 do
			criarPeca(modelo, "AnelEnergia_" .. k, Vector3.new(0.08, 1.6 * e + k * 0.3, 1.6 * e + k * 0.3), im * CFrame.new(0, 0, -comp * 0.5) * CFrame.Angles(math.rad(30 * k), math.rad(90), 0), V.Brilho, Enum.PartType.Cylinder, Enum.Material.Neon).Transparency = 0.35
		end
	end
	local ponta = Instance.new("Attachment")
	ponta.Name = "PontaIma"
	ponta.Parent = brilho

	modelo.PrimaryPart = modelo:FindFirstChild("CorpoMochila") :: BasePart
	return modelo
end

-- prévia para telas (ViewportFrame): ancorada, centrada na origem, de frente para -Z
function ModeloIma.previa(imaId: string?): Model
	local m = ModeloIma.construir(imaId, CFrame.new(), Vector3.new(2, 2, 1))
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = true
		end
	end
	return m
end

return ModeloIma
