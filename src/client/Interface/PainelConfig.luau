--!strict
-- Configurações (GDD 15.2: volumes separados). Preferências só deste dispositivo/sessão.

local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")

local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Janela = require(script.Parent.Janela)

local criar = Tema.criar

local PainelConfig = {}

local OPCOES = {
	{ Chave = "Musica", Nome = "Música" },
	{ Chave = "Efeitos", Nome = "Efeitos sonoros" },
	{ Chave = "Sombras", Nome = "Sombras" },
	{ Chave = "DinheiroFlutuante", Nome = "Dinheiro flutuante" },
}

local function grupoSom(nome: string): SoundGroup
	local g = SoundService:FindFirstChild(nome) :: SoundGroup?
	if not g then
		g = criar("SoundGroup", { Name = nome, Volume = 1, Parent = SoundService })
	end
	return g :: SoundGroup
end

local function aplicar(chave: string, valor: boolean)
	if chave == "Musica" then
		grupoSom("Musica").Volume = valor and 0.6 or 0
	elseif chave == "Efeitos" then
		grupoSom("Efeitos").Volume = valor and 1 or 0
	elseif chave == "Sombras" then
		Lighting.GlobalShadows = valor
	end
end

function PainelConfig.criar(pai: Instance): Janela.Janela
	local janela = Janela.nova(pai, "Configuracoes", "CONFIGURAÇÕES", "⚙️", Vector2.new(480, 400))
	local lista = criar("Frame", { Name = "Opcoes", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = janela.Conteudo })
	criar("UIListLayout", { Padding = UDim.new(0, 12), SortOrder = Enum.SortOrder.LayoutOrder, Parent = lista })
	for i, o in OPCOES do
		local linha = criar("Frame", { Name = "Opcao_" .. o.Chave, Size = UDim2.new(1, 0, 0, 58), BackgroundTransparency = 1, LayoutOrder = i, Parent = lista })
		Tema.texto({ Name = "Nome", Text = o.Nome, Size = UDim2.new(1, -140, 1, 0), Max = 24, Parent = linha })
		criar("Frame", { Name = "Separador", Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 1), BorderSizePixel = 0, BackgroundColor3 = Tema.Cor.FundoEscuro, Parent = linha })
		local b = Tema.botao({ Name = "Alternar", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), Size = UDim2.fromOffset(120, 50), Max = 24, Parent = linha })
		local function desenhar()
			local v = (Estado.config :: any)[o.Chave]
			b.Text = v and "Ligado" or "Desligado"
			b.BackgroundColor3 = v and Tema.Cor.Verde or Tema.Cor.Vermelho
		end
		desenhar()
		b.Activated:Connect(function()
			local v = not (Estado.config :: any)[o.Chave]
			Estado.definirConfig(o.Chave, v)
			aplicar(o.Chave, v)
			desenhar()
		end)
		aplicar(o.Chave, (Estado.config :: any)[o.Chave])
	end
	return janela
end

return PainelConfig
