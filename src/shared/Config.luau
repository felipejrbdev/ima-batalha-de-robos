--!strict
-- Configuração central do ÍMÃ! (GDD 5.2: valores ficam aqui, não espalhados nos scripts).
-- Valores marcados como [hipótese] não estão no GDD e devem ser ajustados em teste.

local Config = {}

Config.Ima = {
	-- GDD 4.5 — "Alcance aumenta o raio da área magnética".
	Niveis = {
		{ Raio = 12, Velocidade = 1.00, CustoProximo = 100 },
		{ Raio = 14, Velocidade = 1.15, CustoProximo = 250 },
		{ Raio = 16, Velocidade = 1.30, CustoProximo = 600 },
		{ Raio = 19, Velocidade = 1.50, CustoProximo = 1200 },
		{ Raio = 22, Velocidade = 1.75, CustoProximo = 2500 },
		{ Raio = 26, Velocidade = 2.00, CustoProximo = nil },
	},

	-- Círculo no chão (GDD 4.2)
	CorCirculo = Color3.fromRGB(235, 45, 40),
	TransparenciaCirculo = 0.65,
	DistanciaBorda = 2, -- [hipótese] folga entre o jogador e a borda de trás do círculo

	-- Ritmo da coleta
	IntervaloPedido = 0.12, -- [hipótese] segundos entre pedidos do cliente
	MaxPorPedido = 12, -- [hipótese]
	MaxVoandoPorJogador = 20, -- GDD 4.3: limite de objetos simultâneos em animação

	-- Voo da sucata até o ímã
	VelocidadeVooBase = 34, -- [hipótese] studs/s no nível 1
	DuracaoVooMin = 0.45, -- [hipótese]
	DuracaoVooMax = 1.1, -- [hipótese]
	TempoArranque = 0.14, -- [hipótese] tremida antes de decolar
}

Config.Sucata = {
	-- GDD 5.2 — recompensa por classe. Peso = chance relativa de surgir. [hipótese nos pesos]
	Classes = {
		Comum = { Min = 1, Max = 3, Peso = 90 },
		Incomum = { Min = 5, Max = 8, Peso = 10 },
	},
	Tipos = { "Engrenagem", "Cano", "Chapa", "Parafuso", "Lata", "Mola" },
	TempoReposicao = { 3, 7 }, -- [hipótese] segundos até repor uma sucata coletada
}

-- MultValor multiplica o dinheiro das sucatas pequenas da zona (zonas mais longe valem mais). [hipótese]
Config.Zonas = {
	Zona1 = { MaxSucatas = 45, MaxGrandes = 7, MultValor = 1 },
	Zona2 = { MaxSucatas = 40, MaxGrandes = 7, MultValor = 3 },
	Zona3 = { MaxSucatas = 40, MaxGrandes = 7, MultValor = 8 },
	Zona4 = { MaxSucatas = 40, MaxGrandes = 7, MultValor = 20 },
	Zona5 = { MaxSucatas = 40, MaxGrandes = 7, MultValor = 50 },
}

-- TONÉIS: o robô companheiro quebra a socos e as sucatas de dentro voam sozinhas até o dono.
-- Cada zona tem os seus tonéis; quanto mais forte o tonel, mais vida e mais ataque do robô ele exige.
-- ForcaMin = ataque total do robô (chassi + peças) necessário. Dinheiro = total fixo que o tonel dá
-- (dividido entre as sucatas que voam até o dono). [hipótese]
local RGB = Color3.fromRGB
Config.Toneis = {
	Zona1 = {
		{
			Nome = "TonelEnferrujado", Vida = 60, ForcaMin = 0, Pedacos = 5, Dinheiro = 100, ChanceIncomum = 0.1, Peso = 3,
			Cor = RGB(132, 82, 52), CorAro = RGB(88, 54, 36), CorFerrugem = RGB(178, 96, 48),
		},
		{
			Nome = "TonelOxidado", Vida = 150, ForcaMin = 0, Pedacos = 9, Dinheiro = 250, ChanceIncomum = 0.25, Peso = 1,
			Cor = RGB(74, 108, 98), CorAro = RGB(52, 64, 62), CorFerrugem = RGB(166, 92, 50),
		},
	},
	-- Brilho = faixa de luz no meio do tonel (tonéis "especiais")
	Zona2 = {
		{
			Nome = "TamborOleo", Vida = 320, ForcaMin = 16, Pedacos = 7, Dinheiro = 600, ChanceIncomum = 0.15, Peso = 3,
			Cor = RGB(38, 40, 46), CorAro = RGB(82, 84, 92), CorFerrugem = RGB(96, 76, 44),
		},
		{
			Nome = "BarrilToxico", Vida = 700, ForcaMin = 20, Pedacos = 10, Dinheiro = 1200, ChanceIncomum = 0.3, Peso = 1,
			Cor = RGB(226, 186, 40), CorAro = RGB(60, 60, 66), CorFerrugem = RGB(150, 118, 30), Brilho = RGB(120, 255, 90),
		},
	},
	Zona3 = {
		{
			Nome = "BarrilPolvora", Vida = 900, ForcaMin = 22, Pedacos = 10, Dinheiro = 2500, ChanceIncomum = 0.2, Peso = 3,
			Cor = RGB(122, 80, 46), CorAro = RGB(58, 58, 64), CorFerrugem = RGB(88, 56, 32),
		},
		{
			Nome = "CofreNavio", Vida = 1700, ForcaMin = 26, Pedacos = 14, Dinheiro = 5000, ChanceIncomum = 0.35, Peso = 1,
			Cor = RGB(64, 110, 96), CorAro = RGB(40, 60, 56), CorFerrugem = RGB(184, 176, 156), Brilho = RGB(255, 210, 90),
		},
	},
	Zona4 = {
		{
			Nome = "TonelRadioativo", Vida = 2300, ForcaMin = 28, Pedacos = 14, Dinheiro = 10000, ChanceIncomum = 0.3, Peso = 3,
			Cor = RGB(74, 84, 62), CorAro = RGB(40, 44, 40), CorFerrugem = RGB(196, 196, 80), Brilho = RGB(130, 255, 60),
		},
		{
			Nome = "NucleoReator", Vida = 4000, ForcaMin = 32, Pedacos = 18, Dinheiro = 20000, ChanceIncomum = 0.45, Peso = 1,
			Cor = RGB(204, 212, 222), CorAro = RGB(60, 70, 92), CorFerrugem = RGB(92, 112, 140), Brilho = RGB(90, 200, 255),
		},
	},
	Zona5 = {
		{
			Nome = "CaldeiraVapor", Vida = 5000, ForcaMin = 34, Pedacos = 16, Dinheiro = 35000, ChanceIncomum = 0.4, Peso = 3,
			Cor = RGB(92, 64, 52), CorAro = RGB(40, 36, 34), CorFerrugem = RGB(184, 92, 40), Brilho = RGB(255, 120, 40),
		},
		{
			Nome = "TanqueLocomotiva", Vida = 8000, ForcaMin = 40, Pedacos = 20, Dinheiro = 70000, ChanceIncomum = 0.55, Peso = 1,
			Cor = RGB(40, 60, 92), CorAro = RGB(192, 160, 62), CorFerrugem = RGB(150, 80, 40), Brilho = RGB(255, 200, 90),
		},
	},
}
Config.SucataGrande = {
	TempoReposicao = { 15, 25 },
	AlcanceClique = 300, -- distância máxima do jogador até o tonel clicado
	IntervaloGolpe = 0.6, -- s entre socos (robô capenga é mais lento)
	IntervaloGolpeCapenga = 0.95,
}

-- Personagem
Config.Personagem = {
	Velocidade = 22, -- WalkSpeed (padrão do Roblox: 16)
}

-- Robô companheiro (segue o jogador no HUB e nas zonas)
Config.Companheiro = {
	Escala = 0.8, -- menor que o robô da arena (1.6) para não atrapalhar
	DistanciaVisivel = 160,
}

-- GDD 3.3 / 5.3 — regiões e custo de desbloqueio. Teste com até 5 zonas (decisão do criador).
-- Teleporte (botão Teleporte do HUD): HUB, Zona 1 e cada 5ª zona (5, 10, 15...).
Config.TELEPORTE_A_CADA = 5
function Config.temTeleporte(numero: number?): boolean
	return numero == nil or numero == 1 or numero % Config.TELEPORTE_A_CADA == 0 -- HUB, Zona 1 e cada 5ª
end

Config.Regioes = {
	{ Id = "Zona1", Numero = 1, Nome = "Ferro-velho", Custo = 0 },
	{ Id = "Zona2", Numero = 2, Nome = "Depósito Industrial", Custo = 1000 },
	{ Id = "Zona3", Numero = 3, Nome = "Estaleiro Abandonado", Custo = 5000 },
	{ Id = "Zona4", Numero = 4, Nome = "Usina Desativada", Custo = 20000 },
	{ Id = "Zona5", Numero = 5, Nome = "Pátio de Trens Enferrujado", Custo = 75000 },
}

-- GDD 6.2 / 6.3 — raridades e chance dentro de um drop de peça.
Config.Raridades = {
	{ Nome = "Comum", Chance = 55, Cor = Color3.fromRGB(176, 182, 192), Venda = 15, Compra = 250 },
	{ Nome = "Incomum", Chance = 27, Cor = Color3.fromRGB(110, 205, 110), Venda = 40, Compra = 600 },
	{ Nome = "Rara", Chance = 13, Cor = Color3.fromRGB(80, 160, 240), Venda = 100, Compra = 1200 },
	{ Nome = "Épica", Chance = 4, Cor = Color3.fromRGB(175, 110, 235), Venda = 300, Compra = 3000 },
	{ Nome = "Lendária", Chance = 1, Cor = Color3.fromRGB(250, 170, 50), Venda = 900, Compra = 8000 },
}
-- Venda = valor de revenda base; Compra = preço na Loja. [hipótese] (GDD 5.4/5.5: compra direta sem sorte,
-- revenda menor que a compra, variando com a raridade)

-- GDD 5.7 — meta: ~1 peça comum/incomum a cada 2–4 min de coleta ativa, com proteção contra azar.
Config.Drop = {
	-- ~1 peça a cada 35 sucatas em média (antes ~85); proteção contra azar mais forte. [hipótese]
	ChanceBase = 0.0105, -- [hipótese] chance por sucata comum coletada
	IncrementoAzar = 0.00044, -- [hipótese] soma por sucata coletada sem achar peça (zera ao achar)
	MultiplicadorIncomum = 3, -- [hipótese] sucata incomum tem chance maior (GDD 4.4 sucata especial)
}

-- GDD 6.4 — capacidade da mochila de peças (10 iniciais: decisão do criador em 17/11/2026).
Config.Mochila = {
	CapacidadeInicial = 10,
	AvisoQuaseCheia = 2, -- avisa quando faltarem 2 espaços ou menos [hipótese]
}

-- GDD 9.1 — progressão geral.
Config.Progressao = {
	XPPorSucata = { Comum = 1, Incomum = 3 }, -- [hipótese]
	XPDescobrirArea = 25, -- [hipótese]
	XPPrimeiraPeca = 10, -- [hipótese] primeira vez que encontra um tipo de peça
}
function Config.xpParaProximoNivel(nivel: number): number
	return math.floor(50 * nivel ^ 1.5) -- [hipótese]
end

-- GDD 9.4 — divisões de arena por rating.
Config.Divisoes = {
	{ Nome = "Ferro", Min = 0, Cor = Color3.fromRGB(150, 156, 166) },
	{ Nome = "Bronze", Min = 500, Cor = Color3.fromRGB(205, 130, 70) },
	{ Nome = "Prata", Min = 800, Cor = Color3.fromRGB(205, 215, 228) },
	{ Nome = "Ouro", Min = 1100, Cor = Color3.fromRGB(250, 200, 60) },
	{ Nome = "Platina", Min = 1400, Cor = Color3.fromRGB(110, 220, 210) },
	{ Nome = "Diamante", Min = 1700, Cor = Color3.fromRGB(120, 170, 255) },
}
function Config.divisaoDe(rating: number)
	local atual = Config.Divisoes[1]
	for _, d in Config.Divisoes do
		if rating >= d.Min then
			atual = d
		end
	end
	return atual
end

function Config.raridade(nome: string)
	for _, r in Config.Raridades do
		if r.Nome == nome then
			return r
		end
	end
	return Config.Raridades[1]
end

function Config.nivelIma(nivel: number?)
	local n = math.clamp(nivel or 1, 1, #Config.Ima.Niveis)
	return Config.Ima.Niveis[n]
end

-- ===== Mochilas-ímã (compradas na Loja, trocadas na Mochila) =====
-- Quanto mais caro: raio maior, sucata voa mais rápido e mais SORTE (peças de raridade melhor).
-- A sorte NÃO aumenta a chance de achar peça, só melhora a raridade quando acha. [hipótese]
local RGBi = Color3.fromRGB
Config.Imas = {
	{
		Id = "MochilaIniciante", Nome = "Mochila Iniciante", Preco = 0, Raio = 10, Velocidade = 0.9, Sorte = 0,
		Descricao = "Tecido marrom remendado e um ímã velho. Dá para o começo.",
		Visual = { Corpo = RGBi(120, 82, 52), Tampa = RGBi(96, 64, 40), Material = Enum.Material.Fabric, Detalhe = RGBi(150, 112, 70), Tubo = RGBi(110, 104, 96), Ima = RGBi(170, 70, 56), Pontas = RGBi(170, 170, 176), Escala = 0.9, Remendos = true },
	},
	{
		Id = "MochilaBasica", Nome = "Mochila Básica", Preco = 500, Raio = 12, Velocidade = 1.05, Sorte = 0.05,
		Descricao = "Mochila de lona com ímã de ferrite. Confiável.",
		Visual = { Corpo = RGBi(62, 70, 88), Tampa = RGBi(44, 48, 60), Material = Enum.Material.SmoothPlastic, Detalhe = RGBi(240, 190, 40), Tubo = RGBi(240, 190, 40), Ima = RGBi(222, 52, 44), Pontas = RGBi(214, 214, 220), Escala = 1 },
	},
	{
		Id = "ImaReforcado", Nome = "Ímã Reforçado", Preco = 3000, Raio = 14, Velocidade = 1.25, Sorte = 0.1,
		Descricao = "Placas de aço e um ímã maior. Puxa mais longe.",
		Visual = { Corpo = RGBi(130, 136, 146), Tampa = RGBi(90, 96, 106), Material = Enum.Material.Metal, Detalhe = RGBi(230, 120, 40), Tubo = RGBi(90, 96, 106), Ima = RGBi(214, 60, 40), Pontas = RGBi(230, 230, 236), Escala = 1.08 },
	},
	{
		Id = "ImaIndustrial", Nome = "Ímã Industrial", Preco = 15000, Raio = 17, Velocidade = 1.5, Sorte = 0.18,
		Descricao = "Tirado de um guindaste de ferro-velho. Pesado e forte.",
		Visual = { Corpo = RGBi(232, 176, 40), Tampa = RGBi(40, 40, 46), Material = Enum.Material.Metal, Detalhe = RGBi(40, 40, 46), Tubo = RGBi(60, 60, 66), Ima = RGBi(60, 64, 72), Pontas = RGBi(240, 190, 40), Escala = 1.15, Listras = true },
	},
	{
		Id = "ImaEletromagnetico", Nome = "Eletroímã", Preco = 60000, Raio = 21, Velocidade = 1.8, Sorte = 0.28,
		Descricao = "Bobinas de cobre ligadas na bateria. Zumbe e solta faíscas.",
		Visual = { Corpo = RGBi(44, 60, 92), Tampa = RGBi(28, 36, 56), Material = Enum.Material.Metal, Detalhe = RGBi(200, 120, 60), Tubo = RGBi(200, 120, 60), Ima = RGBi(200, 120, 60), Pontas = RGBi(90, 210, 255), Escala = 1.2, Brilho = RGBi(90, 210, 255), Bobinas = true },
	},
	{
		Id = "ImaQuantico", Nome = "Ímã Quântico", Preco = 250000, Raio = 26, Velocidade = 2.2, Sorte = 0.4,
		Descricao = "Tecnologia de outro mundo. Até as peças raras vêm correndo.",
		Visual = { Corpo = RGBi(36, 28, 52), Tampa = RGBi(20, 16, 30), Material = Enum.Material.Metal, Detalhe = RGBi(190, 110, 255), Tubo = RGBi(70, 50, 110), Ima = RGBi(120, 70, 200), Pontas = RGBi(220, 160, 255), Escala = 1.28, Brilho = RGBi(200, 120, 255), Aneis = true },
	},
}
Config.IMA_INICIAL = "MochilaIniciante"
function Config.ima(id: string?): any
	for _, m in Config.Imas do
		if m.Id == id then
			return m
		end
	end
	return Config.Imas[1]
end

-- ===== Robôs do jogador =====
Config.Robos = {
	EspacosIniciais = 10, -- até 10 robôs (decisão do criador)
	MaxEspacos = 10,
}

-- ===== Loja de Robux (Developer Products) =====
-- Crie cada produto no site do Roblox (Criações > o jogo > Monetização > Developer Products)
-- e COLE O ID em ProdutoId. Com ProdutoId = 0, só no Studio a compra é simulada (teste).
Config.ProdutosRobux = {
	{ Chave = "MoedasP", Nome = "Saco de Moedas", Robux = 49, Tipo = "Dinheiro", Valor = 5000, ProdutoId = 0, Icone = "💰" },
	{ Chave = "MoedasM", Nome = "Baú de Moedas", Robux = 199, Tipo = "Dinheiro", Valor = 50000, ProdutoId = 0, Icone = "🪙" },
	{ Chave = "MoedasG", Nome = "Cofre de Moedas", Robux = 499, Tipo = "Dinheiro", Valor = 250000, ProdutoId = 0, Icone = "🏦" },
}

-- Dinheiro resumido em todo o jogo: 950 -> $950, 1000 -> $1K, 1500 -> $1.5K, 2000000 -> $2M.
-- Arredonda para BAIXO (nunca mostra mais do que o jogador tem).
local UNIDADES = { { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }
function Config.dinheiro(v: number): string
	v = math.floor(v)
	local sinal = v < 0 and "-" or ""
	v = math.abs(v)
	for _, u in UNIDADES do
		if v >= u[1] then
			local x = v / u[1]
			local txt
			if x < 100 then
				txt = string.format("%.1f", math.floor(x * 10) / 10):gsub("%.0$", "")
			else
				txt = tostring(math.floor(x))
			end
			return sinal .. "$" .. txt .. u[2]
		end
	end
	return sinal .. "$" .. v
end

return Config
