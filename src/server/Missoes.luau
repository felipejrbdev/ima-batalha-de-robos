--!strict
-- Missões guiadas (onboarding). Uma por vez, mostradas no card "Missão Atual" do HUD.
-- A 1ª coleta dá uma PEÇA (não só dinheiro), para ligar coletar -> peças -> construir o robô.
-- Guia = para onde a linha do mundo leva ("Zona", "Oficina", "Loja") ou o botão que pulsa ("Batalha").
-- Eventos: "Sucata" (sucata coletada), "Equipar" (peça equipada), "Quebrar" (robô quebrou sucata grande),
--          "Vitoria" (venceu uma batalha).

local Dados = require(script.Parent.Dados)

local Missoes = {}

export type Missao = { Chave: string, Arg: number?, Tipo: string, Meta: number, Guia: string?, Dinheiro: number?, Peca: string? }

Missoes.LISTA = {
	{ Chave = "MissaoColetar", Arg = 10, Tipo = "Sucata", Meta = 10, Guia = "Zona", Peca = "BracosHidraulicos" },
	{ Chave = "MissaoEquipar", Tipo = "Equipar", Meta = 1, Guia = "Oficina", Dinheiro = 100 },
	{ Chave = "MissaoQuebrar", Arg = 3, Tipo = "Quebrar", Meta = 3, Guia = "Zona", Dinheiro = 150 },
	{ Chave = "MissaoComprar", Tipo = "Comprar", Meta = 1, Guia = "Loja", Dinheiro = 100 },
	{ Chave = "MissaoVencer", Tipo = "Vitoria", Meta = 1, Guia = "Batalha", Dinheiro = 250 },
	-- daqui em diante sem guia: a linha só ajuda nos primeiros momentos
	{ Chave = "MissaoColetar", Arg = 100, Tipo = "Sucata", Meta = 100, Dinheiro = 400 },
} :: { Missao }

-- missão atual para o snapshot do cliente (nil = todas concluídas)
local function atual(p: any): { [string]: any }?
	local m = Missoes.LISTA[p.Missao or 1]
	if not m then
		return nil
	end
	return { Indice = p.Missao, Chave = m.Chave, Arg = m.Arg, Tipo = m.Tipo, Meta = m.Meta, Progresso = p.MissaoProgresso or 0, Guia = m.Guia }
end

function Missoes.evento(j: Player, tipo: string, n: number?)
	local p = Dados.obter(j) :: any
	if not p then
		return
	end
	local m = Missoes.LISTA[p.Missao or 1]
	if not m or m.Tipo ~= tipo then
		return
	end
	p.MissaoProgresso = (p.MissaoProgresso or 0) + (n or 1)
	if p.MissaoProgresso >= m.Meta then
		-- concluída: recompensa e próxima
		p.Missao = (p.Missao or 1) + 1
		p.MissaoProgresso = 0
		Dados.notificar(j, "MissaoConcluida", { Chave = m.Chave, Arg = m.Arg, Meta = m.Meta, Dinheiro = m.Dinheiro, Peca = m.Peca })
		if m.Dinheiro then
			Dados.adicionarDinheiro(j, m.Dinheiro)
		end
		if m.Peca then
			local uid = Dados.adicionarPeca(j, m.Peca)
			if uid then
				p.PecasVistas[m.Peca] = true
				-- avisa como peça encontrada (card com a peça girando em 3D)
				task.delay(1.2, function()
					if j.Parent then
						Dados.notificar(j, "Peca", { Id = m.Peca, Nova = true, Presente = true })
					end
				end)
			end
		end
	end
	Dados.marcarAlterado(j)
end

function Missoes.iniciar()
	-- o snapshot do cliente leva a missão atual; equipar peça conta para a missão
	Dados.extrasSnapshot.Missao = atual
	table.insert(Dados.aoEquipar, function(j: Player)
		Missoes.evento(j, "Equipar", 1)
	end)
	table.insert(Dados.aoComprar, function(j: Player)
		Missoes.evento(j, "Comprar", 1)
	end)
end

return Missoes
