--!strict
-- Miniaturas estáticas renderizadas pelo Studio, com a mesma luz em todo o HUD.
local Icones = {}
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local v = Vector3.new
local rgb = Color3.fromRGB
local prata, luz, ferro = rgb(190, 204, 210), rgb(252, 252, 242), rgb(61, 71, 76)
local ouro, couro, costura = rgb(255, 181, 39), rgb(183, 89, 26), rgb(92, 51, 30)
local verde = rgb(58, 179, 137)

local function bloco(m: Model, pos: Vector3, tam: Vector3, cor: Color3, giro: CFrame?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.Size = tam
	p.Color = cor
	p.Material = Enum.Material.SmoothPlastic
	p.CFrame = CFrame.new(pos) * (giro or CFrame.identity)
	p.Parent = m
	return p
end

local function haste(m: Model, a: Vector3, b: Vector3, largura: number, fundo: number, cor: Color3)
	local delta = b - a
	bloco(m, (a+b)/2, v(delta.Magnitude + largura * 0.28, largura, fundo), cor, CFrame.Angles(0,0,math.atan2(delta.Y,delta.X)))
end

local function disco(m: Model, x: number, y: number, z: number, raio: number, fundo: number, cor: Color3)
	local p = bloco(m, v(x,y,z), v(fundo, raio*2, raio*2), cor, CFrame.Angles(0,math.pi/2,0))
	p.Shape = Enum.PartType.Cylinder
end

local function chave(m: Model)
	haste(m,v(-1,-1,0),v(0.52,0.52,0),0.51,0.33,prata)
	disco(m,-0.98,-0.98,0,0.29,0.34,prata)
	disco(m,-0.98,-0.98,0.18,0.13,0.024,ferro)
	haste(m,v(-0.64,-0.64,0.18),v(0.28,0.28,0.18),0.12,0.03,ferro)
	haste(m,v(0.3,0.34,0),v(0.22,0.99,0),0.35,0.4,prata)
	haste(m,v(0.22,0.99,0),v(0.51,1.32,0),0.27,0.4,prata)
	haste(m,v(0.33,0.34,0),v(0.99,0.29,0),0.37,0.4,prata)
	haste(m,v(0.99,0.29,0),v(1.32,0.59,0),0.26,0.4,prata)
end

local function mochila(m: Model)
	bloco(m,v(0,-0.1,0),v(1.9,1.98,0.8),costura)
	bloco(m,v(0,0,0.12),v(1.82,1.87,0.82),couro)
	bloco(m,v(0,0.46,0.49),v(1.84,0.83,0.26),rgb(224,135,53))
	bloco(m,v(0,-0.53,0.52),v(1.34,0.64,0.33),rgb(205,108,36))
	for _,x in {-0.56,0.56} do
		bloco(m,v(x,0.08,0.66),v(0.2,0.74,0.12),costura)
		bloco(m,v(x,-0.08,0.74),v(0.26,0.17,0.07),ouro)
		bloco(m,v(x*0.7,1,0),v(0.14,0.48,0.19),couro)
	end
	bloco(m,v(0,1.21,0),v(0.9,0.16,0.2),ouro)
end

local function loja(m: Model)
	bloco(m,v(0,-0.28,0),v(2.05,1.64,0.98),rgb(240,173,70))
	bloco(m,v(0,-1.09,0.05),v(2.32,0.19,1.22),costura)
	bloco(m,v(0.48,-0.42,0.51),v(0.68,1.28,0.08),ferro)
	bloco(m,v(-0.48,-0.25,0.54),v(0.84,0.66,0.12),rgb(89,184,199))
	bloco(m,v(-0.48,-0.63,0.6),v(1,0.12,0.23),luz)
	for i = -2,2 do
		local cor = i%2 == 0 and rgb(220,57,39) or luz
		bloco(m,v(i*0.47,0.66,0.23),v(0.47,0.22,1.5),cor,CFrame.Angles(0.24,0,0))
		bloco(m,v(i*0.47,0.36,0.94),v(0.47,0.32,0.15),cor)
	end
end

local function espadas(m: Model)
	for _,s in {-1,1} do
		local z = s*0.2
		local function ponto(d: number, lateral: number): Vector3
			return v(s*(d-lateral),d+lateral,z)
		end
		haste(m,ponto(-1.14,0),ponto(-0.6,0),0.25,0.24,couro)
		haste(m,ponto(-0.62,-0.35),ponto(-0.62,0.35),0.17,0.32,ouro)
		haste(m,ponto(-0.50,0),ponto(0.94,0),0.38,0.22,prata)
		haste(m,ponto(-0.47,0.09)+v(0,0,0.12),ponto(0.91,0.09)+v(0,0,0.12),0.11,0.02,luz)
		local ponta = Instance.new("WedgePart")
		ponta.Size = v(0.22,0.38,0.42)
		ponta.CFrame = CFrame.new(ponto(1.04,0))*CFrame.Angles(0,0,math.rad(s==1 and 45 or 135))*CFrame.Angles(0,-math.pi/2,0)
		ponta.Anchored = true
		ponta.Color = prata
		ponta.Parent = m
		disco(m,-1.15*s,-1.15,z,0.18,0.26,ouro)
	end
end

local function mapa(m: Model)
	for i = -1,1 do
		local rot = CFrame.Angles(0,math.rad(i==0 and 17 or -17),0)
		bloco(m,v(i*0.75,-0.28,0),v(0.82,1.65,0.12),luz,rot)
		bloco(m,v(i*0.75,-0.28,0.08),v(0.71,1.48,0.09),i==0 and rgb(48,153,112) or verde,rot)
	end
	haste(m,v(-1,-0.81,0.24),v(-0.4,-0.36,0.24),0.1,0.06,luz)
	haste(m,v(-0.4,-0.36,0.24),v(0.4,-0.5,0.24),0.1,0.06,luz)
	haste(m,v(0.24,0.77,0.39),v(0.57,0.1,0.39),0.27,0.21,ouro)
	haste(m,v(0.91,0.77,0.39),v(0.57,0.1,0.39),0.27,0.21,ouro)
	disco(m,0.57,0.86,0.4,0.47,0.24,ouro)
	disco(m,0.57,0.86,0.54,0.21,0.04,ferro)
end

local function missao(m: Model)
	bloco(m,v(0,0,0),v(1.72,2.2,0.24),costura)
	bloco(m,v(0,0,0.17),v(1.51,1.97,0.12),luz)
	bloco(m,v(0,0.96,0.29),v(0.92,0.32,0.19),ouro)
	disco(m,0,1.2,0.27,0.2,0.15,ouro)
	disco(m,0,1.2,0.36,0.09,0.03,ferro)
	haste(m,v(-0.52,-0.02,0.3),v(-0.15,-0.42,0.3),0.23,0.11,verde)
	haste(m,v(-0.15,-0.42,0.3),v(0.57,0.46,0.3),0.23,0.11,verde)
end

local function ajustes(m: Model)
	for i,s in {-1,1} do
		local y = s*0.56
		bloco(m,v(0,y,0),v(2.1,0.27,0.24),prata)
		bloco(m,v((i-1.5)*1.4,y,0.19),v(0.49,0.74,0.32),luz)
	end
end

local function moeda(m: Model)
	disco(m,0,0,0,1.24,0.4,couro)
	disco(m,0,0,0.19,1.16,0.18,ouro)
	disco(m,0,0,0.3,0.89,0.07,rgb(235,147,24))
	bloco(m,v(0,0,0.38),v(0.85,0.85,0.1),ouro,CFrame.Angles(0,0,math.pi/4))
end

local function robo(m: Model)
	bloco(m,v(0,-0.16,0),v(1.93,1.5,0.91),prata)
	bloco(m,v(0,-0.1,0.5),v(1.58,0.77,0.12),ferro)
	for _,x in {-0.45,0.45} do disco(m,x,-0.08,0.59,0.16,0.1,rgb(99,233,225)) end
	bloco(m,v(0,0.8,0),v(0.12,0.6,0.12),ferro)
	disco(m,0,1.12,0,0.18,0.2,ouro)
end

local modelos: {[string]: (Model)->()} = { Oficina=chave, Mochila=mochila, Loja=loja, Batalha=espadas, Teleporte=mapa, MissaoAtual=missao, Configuracoes=ajustes, Moeda=moeda, Robo=robo }
local pecasPorIcone: {[string]: string} = {
	Cabeca = Pecas.KitInicial.Cabeca, Tronco = Pecas.KitInicial.Tronco,
	Bracos = Pecas.KitInicial.Bracos, Pernas = Pecas.KitInicial.Pernas,
	Arma = "ArmaEspadaLarga", Soco = Pecas.KitInicial.Bracos, Chute = Pecas.KitInicial.Pernas,
}

function Icones.mostrar(pai: GuiObject, id: string): boolean
	local desenhar = modelos[id]
	local modelo: Model
	local idPeca = pecasPorIcone[id]
	if desenhar then
		modelo = Instance.new("Model")
		desenhar(modelo)
	elseif idPeca then
		local catalogo = ReplicatedStorage:FindFirstChild("ModelosRobo")
		local original = catalogo and catalogo:FindFirstChild(idPeca)
		if not original or not original:IsA("Model") then return false end
		modelo = original:Clone()
		modelo:PivotTo(Pecas.poseIcone(idPeca))
	else
		return false
	end
	local vp = Instance.new("ViewportFrame")
	vp.Name = "Miniatura_" .. id
	vp.BackgroundTransparency = 1
	vp.Size = UDim2.fromScale(1,1)
	vp.ZIndex = pai.ZIndex
	vp.Ambient = rgb(145,147,153)
	vp.LightColor = rgb(255,246,221)
	vp.LightDirection = v(-0.6,-0.9,-1)
	modelo.Parent = vp
	local centro,tam = modelo:GetBoundingBox()
	local cam = Instance.new("Camera")
	cam.FieldOfView = 26
	local distancia = math.max(tam.X,tam.Y,tam.Z)*2.58
	local direcao = if idPeca then v(-0.43,0.22,-1) else v(0.34,0.27,1)
	cam.CFrame = CFrame.lookAt(centro.Position + direcao.Unit*distancia,centro.Position)
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Parent = pai
	return true
end

return Icones
