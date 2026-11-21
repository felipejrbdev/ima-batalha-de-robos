--!strict
-- Tema visual da interface do ÍMÃ!: versão low-poly/industrial da referência de HUD.
-- Painéis grafite com contorno grosso, cantos levemente chanfrados, rebites e destaque amarelo
-- de "faixa de alerta" (mesma linguagem do placar, letreiros e portão do mapa).

local TweenService = game:GetService("TweenService")

local Tema = {}

-- Paleta branco-acinzentada (predominantemente branca), com amarelo só como destaque.
Tema.Cor = {
	Fundo = Color3.fromRGB(240, 241, 244), -- painéis
	FundoClaro = Color3.fromRGB(252, 252, 253), -- botões / cartões
	FundoEscuro = Color3.fromRGB(214, 218, 225), -- trilhos de barras, áreas internas
	Borda = Color3.fromRGB(160, 166, 178), -- contornos
	Amarelo = Color3.fromRGB(246, 190, 44),
	AmareloEscuro = Color3.fromRGB(214, 156, 30),
	Texto = Color3.fromRGB(46, 50, 62),
	TextoSuave = Color3.fromRGB(116, 122, 136),
	ContornoTexto = Color3.fromRGB(255, 255, 255),
	Verde = Color3.fromRGB(96, 196, 86),
	VerdeEscuro = Color3.fromRGB(56, 150, 52),
	Vermelho = Color3.fromRGB(226, 72, 60),
	VermelhoEscuro = Color3.fromRGB(190, 60, 50),
	Azul = Color3.fromRGB(64, 140, 230),
	Dinheiro = Color3.fromRGB(214, 150, 20),
}

Tema.Fonte = Enum.Font.FredokaOne

type Props = { [string]: any }

function Tema.criar(classe: string, props: Props?, filhos: { Instance }?): any
	local inst = Instance.new(classe)
	local pai = nil
	for k, v in props or {} do
		if k == "Parent" then
			pai = v
		else
			(inst :: any)[k] = v
		end
	end
	for _, f in filhos or {} do
		f.Parent = inst
	end
	if pai then
		inst.Parent = pai
	end
	return inst
end
local criar = Tema.criar

function Tema.cantos(inst: Instance, px: number?)
	criar("UICorner", { Name = "Cantos", CornerRadius = UDim.new(0, px or 8), Parent = inst })
end

function Tema.contorno(inst: Instance, cor: Color3?, espessura: number?)
	criar("UIStroke", {
		Name = "Contorno",
		Color = cor or Tema.Cor.Borda,
		Thickness = espessura or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

-- Gradiente vertical: topo na cor cheia, base escurecida (faceta low-poly).
-- UIGradient multiplica a cor de fundo, então branco = cor original.
function Tema.gradiente(inst: Instance, _claro: number?, escuro: number?)
	local b = 1 - (escuro or 0.14)
	criar("UIGradient", {
		Name = "Gradiente",
		Rotation = 90,
		Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(b, b, b)),
		Parent = inst,
	})
end

-- Texto padrão com contorno escuro (legível sobre o mundo)
function Tema.texto(props: Props): TextLabel
	local t = criar("TextLabel", {
		BackgroundTransparency = 1,
		Font = Tema.Fonte,
		TextColor3 = Tema.Cor.Texto,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	for k, v in props do
		if k ~= "Parent" and k ~= "Max" and k ~= "Contorno" then
			(t :: any)[k] = v
		end
	end
	criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = props.Max or 28, Parent = t })
	if props.Contorno ~= false then
		criar("UIStroke", { Name = "ContornoTexto", Thickness = 1.5, Transparency = 0.2, Color = Tema.Cor.ContornoTexto, Parent = t })
	end
	t.Parent = props.Parent
	return t
end

-- Painel grafite com rebites nos cantos
function Tema.painel(props: Props): Frame
	local f = criar("Frame", {
		BackgroundColor3 = Tema.Cor.Fundo,
		BorderSizePixel = 0,
	})
	for k, v in props do
		if k ~= "Parent" and k ~= "Rebites" then
			(f :: any)[k] = v
		end
	end
	Tema.cantos(f, 10)
	Tema.contorno(f, Tema.Cor.Borda, 3)
	Tema.gradiente(f, 0.06, 0.18)
	if props.Rebites ~= false then
		for i, pos in { UDim2.new(0, 7, 0, 7), UDim2.new(1, -7, 0, 7), UDim2.new(0, 7, 1, -7), UDim2.new(1, -7, 1, -7) } do
			local r = criar("Frame", {
				Name = "Rebite_" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = pos,
				Size = UDim2.fromOffset(6, 6),
				BackgroundColor3 = Tema.Cor.Borda,
				BorderSizePixel = 0,
				ZIndex = (props.ZIndex or 1) + 1,
				Parent = f,
			})
			Tema.cantos(r, 3)
		end
	end
	f.Parent = props.Parent
	return f
end

-- Botão com "afundar" ao clicar
function Tema.botao(props: Props): TextButton
	local cor = props.Cor or Tema.Cor.FundoClaro
	local b = criar("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = cor,
		BorderSizePixel = 0,
		Font = Tema.Fonte,
		Text = props.Texto or "",
		TextColor3 = Tema.Cor.Texto,
		TextScaled = true,
	})
	for k, v in props do
		if k ~= "Parent" and k ~= "Cor" and k ~= "Texto" and k ~= "Max" then
			(b :: any)[k] = v
		end
	end
	Tema.cantos(b, 8)
	Tema.contorno(b, Tema.Cor.Borda, 3)
	Tema.gradiente(b, 0.12, 0.2)
	criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = props.Max or 24, Parent = b })
	criar("UIStroke", { Name = "ContornoTexto", Thickness = 1.5, Transparency = 0.2, Color = Tema.Cor.ContornoTexto, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = b })
	local escala = criar("UIScale", { Name = "EscalaClique", Parent = b })
	b.MouseEnter:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1.05 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.92 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	b.Parent = props.Parent
	return b
end

-- Faixa amarela de título (como a viga do portão)
function Tema.faixaTitulo(pai: Instance, texto: string, icone: string?): Frame
	local f = criar("Frame", {
		Name = "FaixaTitulo",
		Size = UDim2.new(1, 0, 0, 52),
		BackgroundColor3 = Tema.Cor.FundoClaro,
		BorderSizePixel = 0,
		Parent = pai,
	})
	Tema.cantos(f, 10)
	Tema.contorno(f, Tema.Cor.Borda, 3)
	Tema.gradiente(f, 0.1, 0.08)
	-- filete amarelo discreto como destaque
	local filete = criar("Frame", { Name = "FileteDestaque", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 14, 1, -4), Size = UDim2.new(0, 120, 0, 4), BackgroundColor3 = Tema.Cor.Amarelo, BorderSizePixel = 0, Parent = f })
	Tema.cantos(filete, 2)
	Tema.texto({
		Name = "Titulo",
		Text = (icone and (icone .. "  ") or "") .. texto,
		Position = UDim2.fromOffset(18, 6),
		Size = UDim2.new(1, -80, 1, -12),
		Max = 32,
		Parent = f,
	})
	return f
end

-- ===== Escala por tamanho de tela (computador, tablet, celular — GDD 14.7) =====
-- Layout desenhado para 1280x720; tudo é escalado proporcionalmente.
function Tema.escala(): number
	local vp = workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize or Vector2.new(1280, 720)
	return math.clamp(math.min(vp.X / 1280, vp.Y / 720), 0.5, 1.2)
end

-- Faz um UIScale acompanhar a tela.
function Tema.escalarComTela(escala: UIScale)
	local function aplicar()
		escala.Scale = Tema.escala()
	end
	aplicar()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(aplicar)
	end
end

-- Contêiner de tela cheia "virtual" 1280x720 escalado (para layouts tipo Oficina).
function Tema.areaTelaCheia(pai: Instance, nome: string): Frame
	local f = criar("Frame", {
		Name = nome,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Parent = pai,
	})
	local escala = criar("UIScale", { Name = "EscalaTela", Parent = f })
	local function aplicar()
		local s = Tema.escala()
		escala.Scale = s
		f.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	aplicar()
	local cam = workspace.CurrentCamera
	if cam then
		cam:GetPropertyChangedSignal("ViewportSize"):Connect(aplicar)
	end
	return f
end

function Tema.formatarDinheiro(v: number): string
	return require(game:GetService("ReplicatedStorage").Shared.Config).dinheiro(v)
end

function Tema.pulsar(inst: GuiObject, forca: number?)
	local escala = inst:FindFirstChild("EscalaPulso") :: UIScale?
	if not escala then
		escala = criar("UIScale", { Name = "EscalaPulso", Parent = inst })
	end
	local e = escala :: UIScale
	e.Scale = 1 + (forca or 0.12)
	TweenService:Create(e, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
end

return Tema
