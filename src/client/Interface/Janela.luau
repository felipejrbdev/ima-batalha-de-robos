--!strict
-- Molde de janela modal: fundo escurecido + painel + faixa de título + botão fechar.

local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local Tema = require(script.Parent.Tema)
local criar = Tema.criar

local Janela = {}

export type Janela = {
	Raiz: Frame,
	Painel: Frame,
	Conteudo: Frame,
	Fechar: TextButton,
	abrir: (Janela) -> (),
	fechar: (Janela) -> (),
	aoFechar: BindableEvent,
}

function Janela.nova(pai: Instance, nome: string, titulo: string, icone: string, tamanho: Vector2): Janela
	-- a tela de painéis ignora a barra do Roblox: o escurecido cobre tudo
	local raiz = criar("Frame", {
		Name = "Janela_" .. nome,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.45,
		Visible = false,
		ZIndex = 10,
		Parent = pai,
	})
	-- clicar fora fecha
	local fundo = criar("TextButton", {
		Name = "FundoFechar",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		ZIndex = 10,
		Parent = raiz,
	})
	-- suporte com a escala da tela; o painel dentro dele tem a escala da animação de abrir
	local suporte = criar("Frame", {
		Name = "Suporte",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(tamanho.X, tamanho.Y),
		BackgroundTransparency = 1,
		ZIndex = 11,
		Parent = raiz,
	})
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = suporte }))
	local painel = Tema.painel({
		Name = "Painel",
		Size = UDim2.fromScale(1, 1),
		Active = true, -- segura o clique: clicar no painel não fecha a janela
		ZIndex = 11,
		Parent = suporte,
	})
	criar("UIScale", { Name = "EscalaAbrir", Parent = painel })
	-- botão invisível atrás do conteúdo: segura o clique (Active sozinho não impede o clique de chegar ao fundo)
	criar("TextButton", { Name = "BloqueioClique", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, ZIndex = 0, Parent = painel }) -- atrás do conteúdo
	local faixa = Tema.faixaTitulo(painel, titulo, icone)
	faixa.Position = UDim2.fromOffset(0, 0)
	local fechar = Tema.botao({
		Name = "BotaoFechar",
		Texto = "",
		Cor = Tema.Cor.Vermelho,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 10, 0, -10),
		Size = UDim2.fromOffset(48, 48),
		Max = 28,
		ZIndex = 20,
		Parent = painel,
	})
	require(script.Parent.Arte).icone(fechar, "Fechar", 0.5, 0.5, 0.55, Color3.new(1, 1, 1))
	local conteudo = criar("Frame", {
		Name = "Conteudo",
		Position = UDim2.fromOffset(16, 64),
		Size = UDim2.new(1, -32, 1, -80),
		BackgroundTransparency = 1,
		Parent = painel,
	})
	local j = {
		Raiz = raiz,
		Painel = painel,
		Conteudo = conteudo,
		Fechar = fechar,
		aoFechar = Instance.new("BindableEvent"),
	} :: any
	function j.abrir(self: Janela)
		-- centraliza na área abaixo da barra do Roblox (o inset só é confiável depois do carregamento)
		suporte.Position = UDim2.new(0.5, 0, 0.5, GuiService:GetGuiInset().Y / 2)
		self.Raiz.Visible = true
		local e = self.Painel:FindFirstChild("EscalaAbrir") :: UIScale
		e.Scale = 0.85
		TweenService:Create(e, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	function j.fechar(self: Janela)
		if self.Raiz.Visible then
			self.Raiz.Visible = false
			self.aoFechar:Fire()
		end
	end
	fechar.Activated:Connect(function()
		j:fechar()
	end)
	fundo.Activated:Connect(function()
		j:fechar()
	end)
	return j
end

return Janela
