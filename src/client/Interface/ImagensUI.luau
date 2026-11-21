--!strict
-- Imagens de HUD desenhadas pelo criador (assets/references/hud_maps_ideas/UI, versão "_" industrial, SEM texto),
-- enviadas ao Roblox. Recortadas no conteúdo, sem pontinhos soltos, reduzidas para no máximo 1024 px.
-- Os textos são escritos pelo jogo (ver Textos.luau), então mudam conforme o idioma do jogador.
-- Tamanho = largura x altura da imagem enviada (mantém a proporção).
-- Rotulo = área livre do botão onde vai o nome, em px da imagem: { x0, x1, y0, y1 }.

return {
	BotaoOficina = { Id = "rbxassetid://113909771668518", Tamanho = Vector2.new(1024, 319), Rotulo = { 40, 560, 69, 278 } },
	BotaoMochila = { Id = "rbxassetid://80633277657931", Tamanho = Vector2.new(1002, 333), Rotulo = { 40, 600, 72, 279 } },
	BotaoLoja = { Id = "rbxassetid://91056584399307", Tamanho = Vector2.new(1005, 341), Rotulo = { 40, 515, 87, 297 } },
	BotaoBatalha = { Id = "rbxassetid://98277398291640", Tamanho = Vector2.new(1024, 279), Rotulo = { 470, 940, 34, 244 } },
	BotaoMapa = { Id = "rbxassetid://120198825287598", Tamanho = Vector2.new(1024, 325), Rotulo = { 450, 940, 83, 288 } },
	BotaoConfiguracoes = { Id = "rbxassetid://133992763950836", Tamanho = Vector2.new(990, 1010) }, -- circular, sem texto
	MissaoAtual = { Id = "rbxassetid://83421651684561", Tamanho = Vector2.new(1024, 346), Rotulo = { 345, 910, 75, 182, 0.95 } }, -- título (5º valor: altura do texto, fração da área); objetivo vai na faixa escura
	-- NOTIFICACAO_NOVAAREA_ recortada (2017x406 no original, enviada em 1024x206); textos escritos pelo jogo
	NotificacaoNovaArea = { Id = "rbxassetid://100289955588699", Tamanho = Vector2.new(2017, 406) },
	-- NOTIFICACOES_ (3 cards, textos-fantasma apagados). Tamanho = card recortado no ORIGINAL (coordenadas do código).
	NotifPeca = { Id = "rbxassetid://81788238002167", Tamanho = Vector2.new(1527, 302) },
	NotifMissao = { Id = "rbxassetid://106857203580547", Tamanho = Vector2.new(1527, 288) },
	NotifNivel = { Id = "rbxassetid://100195062201682", Tamanho = Vector2.new(1530, 290) },
	PecaEncontrada = { Id = "rbxassetid://87207623315224", Tamanho = Vector2.new(631, 212) },
	-- Loja (LOJAHUD_ / COMPRAS_). Coordenadas no código são em px da imagem ORIGINAL do painel (1448x1086).
	LojaPainel = { Id = "rbxassetid://131856058754309", Tamanho = Vector2.new(1448, 1060) }, -- faixa das abas vazia
	LojaCard = { Id = "rbxassetid://133065308270127", Tamanho = Vector2.new(387, 334) }, -- selo azul e nome apagados
	-- abas separadas (LOJAHUD_ v2): versão normal e selecionada (laranja)
	LojaAbas = {
		{ Normal = "rbxassetid://110960185487837", Selecionada = "rbxassetid://111169623540464" }, -- cabeças
		{ Normal = "rbxassetid://104022569324160", Selecionada = "rbxassetid://73066464875783" }, -- torso
		{ Normal = "rbxassetid://78439062074998", Selecionada = "rbxassetid://127410955149809" }, -- braços
		{ Normal = "rbxassetid://83077082329595", Selecionada = "rbxassetid://105765236216750" }, -- pernas
		{ Normal = "rbxassetid://134945108448972", Selecionada = "rbxassetid://91506387585778" }, -- especiais
	},
	CartaoJogador = { Id = "rbxassetid://128479335892287", Tamanho = Vector2.new(1024, 412) }, -- janela do avatar transparente
}
