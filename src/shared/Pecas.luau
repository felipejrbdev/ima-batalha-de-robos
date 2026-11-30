--!strict
-- Catálogo de peças de robô (GDD 7.2–7.4). Poucas peças de teste para o protótipo (GDD 19.1).
-- Exemplos do GDD 7.4 usam os valores do documento; o resto é [hipótese] de balanceamento.
-- Cada Id tem um modelo pronto em ReplicatedStorage.ModelosRobo.<Id> (GDD 7.7).

export type Atributos = { Vida: number?, Ataque: number?, Defesa: number?, Velocidade: number?, Energia: number? }
export type Peca = {
	Nome: string,
	Slot: string,
	Raridade: string,
	Atributos: Atributos,
	Descricao: string,
	Alcance: number?, -- armas: alcance extra do golpe (studs da simulação)
}

local Pecas = {}

-- "Arma" é opcional (vai na mão direita, preso ao EncaixeArma dos braços)
Pecas.Slots = { "Cabeca", "Tronco", "Bracos", "Pernas", "Arma" }
Pecas.NomeSlot = { Cabeca = "Cabeça", Tronco = "Tronco", Bracos = "Braços", Pernas = "Pernas", Arma = "Arma" }
Pecas.NomeSlotPlural = { Cabeca = "Cabeças", Tronco = "Troncos", Bracos = "Braços", Pernas = "Pernas", Arma = "Armas" }
Pecas.IconeSlot = { Cabeca = "🤖", Tronco = "🛡️", Bracos = "🦾", Pernas = "🦿", Arma = "⚔️" }
Pecas.Atributos = { "Vida", "Ataque", "Defesa", "Velocidade", "Energia" }
Pecas.NomeAtributo = { Vida = "Vida", Ataque = "Ataque", Defesa = "Defesa", Velocidade = "Velocidade", Energia = "Energia" }

-- Kit inicial equipado no robô (não ocupa a mochila). [hipótese]
-- Peças obrigatórias do corpo: só robô COMPLETO ajuda a quebrar tonéis (arma é opcional)
Pecas.SlotsCorpo = { "Cabeca", "Tronco", "Bracos", "Pernas" }
function Pecas.completo(pecas: { [string]: any }): boolean
	for _, slot in Pecas.SlotsCorpo do
		if not pecas[slot] then
			return false
		end
	end
	return true
end

Pecas.KitInicial = { Cabeca = "CabecaBasica", Tronco = "TroncoBasico", Bracos = "BracosBasicos", Pernas = "PernasBasicas" }

Pecas.Catalogo = {
	-- Cabeças: velocidade, precisão, leitura (GDD 7.2)
	CabecaBasica = { Nome = "Cabeça Básica", Slot = "Cabeca", Raridade = "Comum", Atributos = { Velocidade = 2 }, Descricao = "Visor simples de fábrica. Faz o básico." },
	CabecaRadar = { Nome = "Cabeça de Radar", Slot = "Cabeca", Raridade = "Incomum", Atributos = { Velocidade = 8 }, Descricao = "Antena giratória que melhora a leitura tática." },
	CabecaVisorTatico = { Nome = "Visor Tático", Slot = "Cabeca", Raridade = "Rara", Atributos = { Velocidade = 10, Ataque = 4, Vida = -4 }, Descricao = "Mira afiada, mas a carcaça é frágil." },
	CabecaMonarca = { Nome = "Cabeça Monarca", Slot = "Cabeca", Raridade = "Lendária", Atributos = { Velocidade = 14, Ataque = 6, Energia = 1 }, Descricao = "Coroa de sucata nobre. Raríssima." },
	-- Troncos: vida e defesa
	TroncoBasico = { Nome = "Tronco Básico", Slot = "Tronco", Raridade = "Comum", Atributos = { Vida = 20, Defesa = 4 }, Descricao = "Chassi padrão de lata reforçada." },
	TroncoBlindado = { Nome = "Tronco Blindado", Slot = "Tronco", Raridade = "Rara", Atributos = { Vida = 30, Defesa = 10, Velocidade = -4 }, Descricao = "Placas grossas. Aguenta muito, mas pesa." },
	TroncoReator = { Nome = "Tronco Reator", Slot = "Tronco", Raridade = "Épica", Atributos = { Vida = 24, Defesa = 6, Energia = 2, Velocidade = -2 }, Descricao = "Núcleo pulsante que armazena energia extra." },
	-- Braços: ataque e tipo de golpe
	BracosBasicos = { Nome = "Braços Básicos", Slot = "Bracos", Raridade = "Comum", Atributos = { Ataque = 6 }, Descricao = "Pinças simples. Golpe físico." },
	BracosHidraulicos = { Nome = "Braços Hidráulicos", Slot = "Bracos", Raridade = "Incomum", Atributos = { Ataque = 12 }, Descricao = "Pistões potentes. Golpe físico." },
	BracosGarra = { Nome = "Braços Garra", Slot = "Bracos", Raridade = "Rara", Atributos = { Ataque = 16, Velocidade = -2 }, Descricao = "Garras pesadas que esmagam a defesa." },
	-- Pernas: velocidade e resistência
	PernasBasicas = { Nome = "Pernas Básicas", Slot = "Pernas", Raridade = "Comum", Atributos = { Velocidade = 4, Vida = 5 }, Descricao = "Pernas firmes e confiáveis." },
	PernasLeves = { Nome = "Pernas Leves", Slot = "Pernas", Raridade = "Incomum", Atributos = { Velocidade = 15, Vida = -5 }, Descricao = "Rápidas, mas com menor resistência." },
	PernasEsteira = { Nome = "Pernas Esteira", Slot = "Pernas", Raridade = "Rara", Atributos = { Vida = 15, Defesa = 6, Velocidade = -3 }, Descricao = "Esteiras robustas. Lentas e estáveis." },
	-- Armas: ataque e alcance (opcionais; sem arma o robô luta com os punhos)
	ArmaAdaga = { Nome = "Adaga de Sucata", Slot = "Arma", Raridade = "Comum", Alcance = 0.3, Atributos = { Ataque = 4, Velocidade = 3 }, Descricao = "Curta e leve. Não atrapalha os movimentos." },
	ArmaEspadaLarga = { Nome = "Espada Larga", Slot = "Arma", Raridade = "Incomum", Alcance = 1, Atributos = { Ataque = 8, Defesa = 2 }, Descricao = "Lâmina reta e pesada, com guarda que protege a mão." },
	ArmaLaminaLonga = { Nome = "Lâmina Longa", Slot = "Arma", Raridade = "Rara", Alcance = 1.6, Atributos = { Ataque = 12, Velocidade = 2 }, Descricao = "Sabre curvo de longo alcance. Corta antes de chegar perto." },
	ArmaMacaEspinhosa = { Nome = "Maça Espinhosa", Slot = "Arma", Raridade = "Épica", Alcance = 1.2, Atributos = { Ataque = 16, Velocidade = -3 }, Descricao = "Haste cheia de espinhos. Lenta, mas cada golpe dói." },
} :: { [string]: Peca }

-- pose para vitrines 3D (ícones/prévias): armas ficam na diagonal com a lâmina de frente;
-- o resto fica como está (frente = -Z)
function Pecas.poseIcone(id: string): CFrame
	local p = Pecas.Catalogo[id]
	if p and p.Slot == "Arma" then
		return CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.new(0.8, -0.6, 0), Vector3.new(-0.6, -0.8, 0))
	end
	return CFrame.new()
end

function Pecas.obter(id: string): Peca?
	return Pecas.Catalogo[id]
end

-- Poder Total exibido na Oficina. [hipótese]
function Pecas.poder(totais: Atributos): number
	return math.max(0, math.floor((totais.Vida or 0) * 0.5 + (totais.Ataque or 0) * 2 + (totais.Defesa or 0) * 2 + (totais.Velocidade or 0) * 1.5 + (totais.Energia or 0) * 10))
end

function Pecas.somar(ids: { string }): Atributos
	local t = { Vida = 0, Ataque = 0, Defesa = 0, Velocidade = 0, Energia = 0 }
	for _, id in ids do
		local p = Pecas.Catalogo[id]
		if p then
			for k, v in p.Atributos :: any do
				t[k] += v
			end
		end
	end
	return t
end

return Pecas
