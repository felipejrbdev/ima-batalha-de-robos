--!strict
-- Painéis de sistemas que ainda não foram implementados (Loja, Batalhas, Missões).
-- Mostram o que vai existir (conforme o GDD), marcados claramente como "EM BREVE".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tema = require(script.Parent.Tema)
local Janela = require(script.Parent.Janela)

local Textos = require(script.Parent.Textos)
local Arte = require(script.Parent.Arte)
local criar = Tema.criar

local PainelEmBreve = {}

type Item = { Icone: string, Titulo: string, Texto: string }

local function painel(pai: Instance, nome: string, titulo: string, icone: string, itens: { Item }): Janela.Janela
	local janela = Janela.nova(pai, nome, titulo, icone, Vector2.new(760, 460))
	local lista = criar("Frame", { Name = "Itens", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = janela.Conteudo })
	criar("UIGridLayout", {
		CellSize = UDim2.new(1 / #itens, -10 * (#itens - 1) / #itens, 1, 0),
		CellPadding = UDim2.fromOffset(10, 0),
		Parent = lista,
	})
	for i, it in itens do
		local card = Tema.painel({ Name = "Item_" .. i, BackgroundColor3 = Tema.Cor.FundoClaro, LayoutOrder = i, Parent = lista })
		Arte.icone(card, it.Icone, 0.5, 0.17, 0.17, Color3.fromRGB(36, 83, 85))
		Tema.texto({ Name = "Titulo", Text = it.Titulo, TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromOffset(10, 116), Size = UDim2.new(1, -20, 0, 34), Max = 26, Parent = card })
		Tema.texto({ Name = "Texto", Text = it.Texto, TextColor3 = Tema.Cor.TextoSuave, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Top, Position = UDim2.fromOffset(14, 156), Size = UDim2.new(1, -28, 0, 110), Max = 16, Parent = card })
		local selo = criar("Frame", { Name = "SeloEmBreve", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -18), Size = UDim2.new(1, -40, 0, 40), BackgroundColor3 = Tema.Cor.FundoEscuro, Rotation = -3, Parent = card })
		Tema.cantos(selo, 6)
		Tema.contorno(selo, Tema.Cor.Amarelo, 2)
		Tema.texto({ Name = "Texto", Text = Textos.t("EmBreve"), TextColor3 = Tema.Cor.Texto, TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Max = 20, Parent = selo })
	end
	return janela
end

function PainelEmBreve.loja(pai: Instance): Janela.Janela
	local n1 = Config.Ima.Niveis[1]
	return painel(pai, "Loja", "LOJA", "🛒", {
		{ Icone = "🧲", Titulo = "Melhorias do Ímã", Texto = string.format("Alcance, Força e Velocidade.\nPróximo nível: %s", Tema.formatarDinheiro(n1.CustoProximo or 0)) },
		{ Icone = "🔩", Titulo = "Peças", Texto = "Compra direta de peças, sem sorte. Seleção que muda de tempos em tempos." },
		{ Icone = "🚜", Titulo = "Veículos", Texto = "Trator magnético: mais rápido e com área maior." },
	})
end

function PainelEmBreve.batalhas(pai: Instance): Janela.Janela
	return painel(pai, "Batalhas", "BATALHAS", "⚔️", {
		{ Icone = "🎯", Titulo = "Treinamento", Texto = "Aprenda atacar, defender, carregar e usar habilidades sem pressão." },
		{ Icone = "🤖", Titulo = "PvE", Texto = "Enfrente máquinas do jogo e ganhe XP e dinheiro." },
		{ Icone = "🏆", Titulo = "PvP", Texto = "Desafie outros jogadores e suba de divisão: Ferro → Diamante." },
	})
end

function PainelEmBreve.missoes(pai: Instance): Janela.Janela
	return painel(pai, "Missoes", Textos.t("Missoes"), "📜", {
		{ Icone = "MissaoAtual", Titulo = Textos.t("Diarias"), Texto = Textos.t("ExemploDiario") },
		{ Icone = "Competitivo", Titulo = Textos.t("Semanais"), Texto = Textos.t("ExemploSemanal") },
	})
end

return PainelEmBreve
