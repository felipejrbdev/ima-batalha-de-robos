--!strict
-- Perfil do jogador no servidor (GDD 17.1 / 17.2). O servidor é a única autoridade.
-- SALVAMENTO (DataStore "PerfisJogadores_v1", chave "j_<UserId>"):
--   • carrega ao entrar, salva a cada 60 s (se mudou), ao sair e quando o servidor fecha (BindToClose);
--   • TRAVA DE SESSÃO: o registro guarda qual servidor (JobId) está com o jogador. Outro servidor espera
--     a trava sair (ex.: teleporte para a arena PvP) antes de carregar, e nunca sobrescreve o perfil de quem
--     não é dono. Trava sem renovação há 90 s é considerada abandonada (servidor caiu);
--   • se o DataStore falhar, o jogador joga com um perfil temporário que NÃO é salvo (não apaga o real).
--
-- Peças: cada peça física é uma instância única (Uid) com um Id do catálogo.
--   Pecas[uid] = { Id, Favorita }
--   Robos = até EspacosRobo robôs { Id, Nome, Pecas[slot] = uid, Ativo }. Ativo = ajuda a quebrar tonéis.
--   Robo = Robos[RoboAtual].Pecas (o robô em edição na Oficina; é o que luta nas batalhas).
--   Uma peça só pode estar em UM robô. Peças não têm limite (a mochila não enche).
-- Mochilas-ímã: Imas[id] = true (compradas), ImaEquipado = id (Config.Imas).

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Remotos = require(script.Parent.Remotos)

export type PecaInst = { Id: string, Favorita: boolean, Ordem: number }
export type Perfil = {
	Dinheiro: number,
	Nivel: number,
	XP: number,
	Rating: number,
	Capacidade: number,
	Pecas: { [string]: PecaInst },
	Robo: { [string]: string? },
	Robos: { any },
	RoboAtual: number,
	EspacosRobo: number,
	Imas: { [string]: boolean },
	ImaEquipado: string,
	PecasVistas: { [string]: boolean },
	Descobertas: { [string]: boolean },
	ZonasDesbloqueadas: { [string]: boolean },
	SucatasSemPeca: number,
	ContadorOrdem: number,
	Missao: number, -- índice em Missoes.LISTA
	MissaoProgresso: number,
	Recibos: { [string]: boolean }, -- compras de Robux já entregues (PurchaseId)
}

local Dados = {}

-- ganchos para outros módulos (evita require circular): campos extras no snapshot, aviso ao equipar
-- e aviso a cada mudança do perfil
Dados.extrasSnapshot = {} :: { [string]: (any) -> any }
Dados.aoEquipar = {} :: { (Player) -> () }
Dados.aoComprar = {} :: { (Player) -> () }
Dados.aoTrocarIma = {} :: { (Player) -> () }
Dados.Acoes = nil :: any -- preenchido abaixo (outros módulos chamam ações direto)
Dados.aoAlterar = {} :: { (Player, any) -> () }

local perfis: { [Player]: Perfil } = {}
local envioPendente: { [Player]: boolean } = {}

local function novoUid(): string
	return HttpService:GenerateGUID(false)
end

local function criarPerfil(): Perfil
	local p: Perfil = {
		Dinheiro = 0,
		Nivel = 1,
		XP = 0,
		Rating = 0,
		Capacidade = 9999, -- peças sem limite
		Pecas = {},
		Robo = {},
		Robos = {},
		RoboAtual = 1,
		EspacosRobo = Config.Robos.EspacosIniciais,
		Imas = { [Config.IMA_INICIAL] = true },
		ImaEquipado = Config.IMA_INICIAL,
		PecasVistas = {},
		Descobertas = {},
		ZonasDesbloqueadas = { Zona1 = true },
		SucatasSemPeca = 0,
		ContadorOrdem = 0,
		Missao = 1,
		MissaoProgresso = 0,
		Recibos = {},
	}
	for slot, id in Pecas.KitInicial do
		local uid = novoUid()
		p.ContadorOrdem += 1
		p.Pecas[uid] = { Id = id, Favorita = false, Ordem = p.ContadorOrdem }
		p.Robo[slot] = uid
		p.PecasVistas[id] = true
	end
	p.Robos[1] = { Id = novoUid(), Nome = "Robô 1", Pecas = p.Robo, Ativo = true }
	return p
end

function Dados.obter(j: Player): Perfil?
	return perfis[j]
end

-- ===================================================================
-- Salvamento
-- ===================================================================
local DataStoreService = game:GetService("DataStoreService")
local RunService = game:GetService("RunService")
local loja: DataStore? = nil
do
	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore("PerfisJogadores_v1")
	end)
	if ok then
		loja = ds
	end
end
local VERSAO_DADOS = 1
local TRAVA_EXPIRA = 90 -- s sem renovar = servidor caiu
local AUTOSAVE = 60
local JOB = (game.JobId ~= "" and game.JobId) or ("studio-" .. HttpService:GenerateGUID(false))

local sujo: { [Player]: boolean } = {} -- mudou desde o último salvamento
local naoSalvar: { [Player]: boolean } = {} -- perfil temporário (DataStore falhou ao carregar)
local salvando: { [Player]: boolean } = {}
Dados.aoCarregar = {} :: { (Player, Perfil) -> () }

local function chave(j: Player): string
	return "j_" .. j.UserId
end

-- só os campos do perfil (sem o atalho p.Robo, que é refeito ao carregar)
local function serializar(p: Perfil): { [string]: any }
	local t = {}
	for k, v in p :: any do
		if k ~= "Robo" then
			t[k] = v
		end
	end
	t.Versao = VERSAO_DADOS
	return t
end

-- perfil salvo -> perfil em uso; campos novos (que não existiam quando salvou) vêm do padrão
local function desserializar(salvo: { [string]: any }): Perfil
	local p = criarPerfil() :: any
	for k, v in salvo do
		if k ~= "Versao" and p[k] ~= nil then
			p[k] = v
		end
	end
	-- consistência: robôs, robô atual e peças que não existem mais
	if type(p.Robos) ~= "table" or #p.Robos == 0 then
		p.Robos = { { Id = novoUid(), Nome = "Robô 1", Pecas = {}, Ativo = false } }
	end
	for _, r in p.Robos do
		r.Pecas = r.Pecas or {}
		for slot, uid in r.Pecas do
			if not p.Pecas[uid] then
				r.Pecas[slot] = nil
			end
		end
	end
	p.RoboAtual = math.clamp(tonumber(p.RoboAtual) or 1, 1, #p.Robos)
	p.Robo = p.Robos[p.RoboAtual].Pecas
	if not p.Imas[p.ImaEquipado] then
		p.ImaEquipado = Config.IMA_INICIAL
	end
	p.EspacosRobo = math.max(p.EspacosRobo or 0, Config.Robos.EspacosIniciais)
	return p :: Perfil
end

-- pcall com novas tentativas (o DataStore pode falhar por limite/rede)
local function tentar<T>(n: number, f: () -> T): (boolean, any)
	local ok, res
	for i = 1, n do
		ok, res = pcall(f)
		if ok then
			return true, res
		end
		warn("[Dados] DataStore falhou (" .. i .. "/" .. n .. "): " .. tostring(res))
		task.wait(1.5 * i)
	end
	return false, res
end

-- Carrega pegando a trava. Se outro servidor ainda está com o jogador (teleporte), espera ele soltar.
local function carregar(j: Player): (Perfil?, boolean)
	if not loja then
		return nil, false
	end
	local inicio = os.clock()
	while j.Parent do
		local travado = false
		local ok, registro = tentar(3, function()
			return (loja :: DataStore):UpdateAsync(chave(j), function(antigo: any)
				antigo = antigo or {}
				local trava = antigo.Sessao
				if trava and trava.Job ~= JOB and os.time() - (trava.Tempo or 0) < TRAVA_EXPIRA then
					travado = true
					return nil -- não mexe: outro servidor ainda é o dono
				end
				antigo.Sessao = { Job = JOB, Tempo = os.time() }
				return antigo
			end)
		end)
		if not ok then
			return nil, false
		end
		if not travado then
			local salvo = registro and registro.Perfil
			return (salvo and desserializar(salvo) or criarPerfil()), true
		end
		if os.clock() - inicio > 30 then
			-- trava presa demais: assume (o outro servidor provavelmente travou ao sair)
			local ok2, reg2 = tentar(3, function()
				return (loja :: DataStore):UpdateAsync(chave(j), function(antigo: any)
					antigo = antigo or {}
					antigo.Sessao = { Job = JOB, Tempo = os.time() }
					return antigo
				end)
			end)
			if not ok2 then
				return nil, false
			end
			local salvo = reg2 and reg2.Perfil
			return (salvo and desserializar(salvo) or criarPerfil()), true
		end
		task.wait(3)
	end
	return nil, false
end

-- Salva (e renova a trava). liberar = solta a trava (o jogador saiu deste servidor).
function Dados.salvar(j: Player, liberar: boolean?): boolean
	local p = perfis[j]
	if not loja or not p or naoSalvar[j] then
		return false
	end
	while salvando[j] do
		task.wait(0.1)
	end
	salvando[j] = true
	local dados = serializar(p)
	sujo[j] = nil
	local perdeuTrava = false
	local ok = tentar(3, function()
		return (loja :: DataStore):UpdateAsync(chave(j), function(antigo: any)
			antigo = antigo or {}
			local trava = antigo.Sessao
			if trava and trava.Job ~= JOB then
				perdeuTrava = true
				return nil -- outro servidor assumiu: não sobrescreve
			end
			antigo.Perfil = dados
			antigo.Sessao = (not liberar) and { Job = JOB, Tempo = os.time() } or nil
			return antigo
		end)
	end)
	salvando[j] = nil
	if not ok then
		sujo[j] = true
	elseif perdeuTrava then
		warn("[Dados] " .. j.Name .. " está em outro servidor; este não salva mais.")
		naoSalvar[j] = true
	end
	return ok and not perdeuTrava
end

-- peças montadas em QUALQUER robô
local function equipadas(p: Perfil): { [string]: boolean }
	local t = {}
	for _, r in p.Robos do
		for _, uid in r.Pecas do
			if uid then
				t[uid] = true
			end
		end
	end
	return t
end
Dados.equipadas = equipadas

function Dados.contarMochila(p: Perfil): number
	local eq = equipadas(p)
	local n = 0
	for uid in p.Pecas do
		if not eq[uid] then
			n += 1
		end
	end
	return n
end

local function snapshot(p: Perfil)
	local lista = {}
	for uid, inst in p.Pecas do
		table.insert(lista, { Uid = uid, Id = inst.Id, Favorita = inst.Favorita, Ordem = inst.Ordem })
	end
	local s: { [string]: any } = {
		Dinheiro = p.Dinheiro,
		Nivel = p.Nivel,
		XP = p.XP,
		XPProximo = Config.xpParaProximoNivel(p.Nivel),
		Rating = p.Rating,
		Capacidade = p.Capacidade,
		NaMochila = Dados.contarMochila(p),
		Pecas = lista,
		Robo = table.clone(p.Robo),
		RoboAtual = p.RoboAtual,
		EspacosRobo = p.EspacosRobo,
		Robos = (function()
			local l = {}
			for i, r in p.Robos do
				local ids = {}
				for slot, uid in r.Pecas do
					local inst = p.Pecas[uid]
					ids[slot] = inst and inst.Id or nil
				end
				l[i] = { Id = r.Id, Nome = r.Nome, Ativo = r.Ativo, Pecas = ids, Uids = table.clone(r.Pecas) }
			end
			return l
		end)(),
		Imas = table.clone(p.Imas),
		ImaEquipado = p.ImaEquipado,
		ZonasDesbloqueadas = table.clone(p.ZonasDesbloqueadas),
		Descobertas = table.clone(p.Descobertas),
	}
	for chave, f in Dados.extrasSnapshot do
		s[chave] = f(p)
	end
	return s
end

-- Agrupa várias mudanças no mesmo frame em um único envio.
function Dados.marcarAlterado(j: Player)
	sujo[j] = true
	if envioPendente[j] then
		return
	end
	envioPendente[j] = true
	task.defer(function()
		envioPendente[j] = nil
		local p = perfis[j]
		if p and j.Parent then
			Remotos.DadosJogador:FireClient(j, snapshot(p))
			for _, f in Dados.aoAlterar do
				task.spawn(f, j, p)
			end
		end
	end)
end

function Dados.notificar(j: Player, tipo: string, dados: any?)
	Remotos.Notificar:FireClient(j, tipo, dados)
end

-- ===== Operações (sempre chamadas pelo servidor) =====

function Dados.adicionarDinheiro(j: Player, valor: number)
	local p = perfis[j]
	if not p or valor <= 0 then
		return
	end
	p.Dinheiro += math.floor(valor)
	Dados.marcarAlterado(j)
end

function Dados.adicionarXP(j: Player, xp: number)
	local p = perfis[j]
	if not p or xp <= 0 then
		return
	end
	p.XP += xp
	while p.XP >= Config.xpParaProximoNivel(p.Nivel) do
		p.XP -= Config.xpParaProximoNivel(p.Nivel)
		p.Nivel += 1
		Dados.notificar(j, "Nivel", { Nivel = p.Nivel })
	end
	Dados.marcarAlterado(j)
end

-- Devolve o uid criado (peças não têm limite).
function Dados.adicionarPeca(j: Player, id: string): string?
	local p = perfis[j]
	if not p or not Pecas.obter(id) then
		return nil
	end
	local uid = novoUid()
	p.ContadorOrdem += 1
	p.Pecas[uid] = { Id = id, Favorita = false, Ordem = p.ContadorOrdem }
	Dados.marcarAlterado(j)
	return uid
end

-- ===== Ações pedidas pelo cliente (validadas) =====

-- slot onde a peça está montada (em qualquer robô) e o robô
local function slotEquipado(p: Perfil, uid: string): (string?, any)
	for _, r in p.Robos do
		for slot, u in r.Pecas do
			if u == uid then
				return slot, r
			end
		end
	end
	return nil, nil
end

local Acoes = {}

function Acoes.Vender(j: Player, p: Perfil, uid: any): (boolean, string)
	if type(uid) ~= "string" then
		return false, "Peça inválida."
	end
	local inst = p.Pecas[uid]
	if not inst then
		return false, "Peça não encontrada."
	end
	if slotEquipado(p, uid) then
		return false, "Remova a peça do robô antes de vender."
	end
	if inst.Favorita then
		return false, "Peça favorita protegida. Desmarque a estrela para vender."
	end
	local dados = Pecas.obter(inst.Id)
	local valor = dados and Config.raridade(dados.Raridade).Venda or 0
	p.Pecas[uid] = nil
	p.Dinheiro += valor
	Dados.marcarAlterado(j)
	return true, "Vendida por " .. Config.dinheiro(valor)
end

-- Venda de várias peças marcadas na Mochila: pula favoritas e equipadas.
function Acoes.VenderLista(j: Player, p: Perfil, lista: any): (boolean, string)
	if type(lista) ~= "table" or #lista == 0 or #lista > 200 then
		return false, "Nada selecionado."
	end
	local n, total = 0, 0
	for _, uid in lista do
		local inst = type(uid) == "string" and p.Pecas[uid]
		if inst and not inst.Favorita and not slotEquipado(p, uid) then
			local dados = Pecas.obter(inst.Id)
			local valor = dados and Config.raridade(dados.Raridade).Venda or 0
			p.Pecas[uid] = nil
			n += 1
			total += valor
		end
	end
	if n == 0 then
		return false, "Nenhuma peça vendável (favoritas e equipadas ficam)."
	end
	p.Dinheiro += total
	Dados.marcarAlterado(j)
	return true, string.format("%d peça(s) vendida(s) por %s", n, Config.dinheiro(total))
end

-- Venda em massa por raridade (GDD 5.5): nunca vende favoritas nem equipadas.
function Acoes.VenderRaridade(j: Player, p: Perfil, raridade: any): (boolean, string)
	if type(raridade) ~= "string" then
		return false, "Raridade inválida."
	end
	local valorUnit = Config.raridade(raridade).Venda
	local n = 0
	for uid, inst in p.Pecas do
		local dados = Pecas.obter(inst.Id)
		if dados and dados.Raridade == raridade and not inst.Favorita and not slotEquipado(p, uid) then
			p.Pecas[uid] = nil
			n += 1
		end
	end
	if n == 0 then
		return false, "Nenhuma peça para vender."
	end
	p.Dinheiro += n * valorUnit
	Dados.marcarAlterado(j)
	return true, string.format("%d peça(s) vendida(s) por %s", n, Config.dinheiro(n * valorUnit))
end

-- Compra direta na Loja (GDD 5.4): preço fixo pela raridade, sem sorte. A peça vai para a mochila.
-- Liberar a próxima zona (paga o custo; precisa ter liberado a anterior)
function Acoes.LiberarZona(j: Player, p: Perfil, zonaId: any): (boolean, string)
	if type(zonaId) ~= "string" then
		return false, "Zona inválida."
	end
	local regiao, anterior
	for i, r in Config.Regioes do
		if r.Id == zonaId then
			regiao = r
			anterior = Config.Regioes[i - 1]
		end
	end
	if not regiao then
		return false, "Zona inválida."
	end
	if p.ZonasDesbloqueadas[zonaId] then
		return false, "Zona já liberada."
	end
	if anterior and not p.ZonasDesbloqueadas[anterior.Id] then
		return false, "Libere a zona " .. anterior.Numero .. " antes."
	end
	if p.Dinheiro < regiao.Custo then
		return false, "Faltam " .. Config.dinheiro(regiao.Custo - p.Dinheiro) .. " para liberar."
	end
	p.Dinheiro -= regiao.Custo
	p.ZonasDesbloqueadas[zonaId] = true
	Dados.marcarAlterado(j)
	Dados.notificar(j, "ZonaLiberada", { Nome = regiao.Nome, Numero = regiao.Numero })
	return true, "Zona " .. regiao.Numero .. " liberada!"
end

function Acoes.Comprar(j: Player, p: Perfil, id: any): (boolean, string)
	local dados = type(id) == "string" and Pecas.obter(id) or nil
	if not dados then
		return false, "Peça inválida."
	end
	local preco = Config.raridade(dados.Raridade).Compra or 0
	if preco <= 0 then
		return false, "Peça indisponível na loja."
	end
	if p.Dinheiro < preco then
		return false, "Dinheiro insuficiente."
	end
	p.Dinheiro -= preco
	local uid = Dados.adicionarPeca(j, id)
	if not uid then
		p.Dinheiro += preco -- devolve se algo falhar
		return false, "Não foi possível comprar."
	end
	p.PecasVistas[id] = true
	Dados.marcarAlterado(j)
	for _, f in Dados.aoComprar do
		task.spawn(f, j)
	end
	return true, dados.Nome .. " comprada!"
end

function Acoes.Favoritar(j: Player, p: Perfil, uid: any): (boolean, string)
	if type(uid) ~= "string" or not p.Pecas[uid] then
		return false, "Peça não encontrada."
	end
	p.Pecas[uid].Favorita = not p.Pecas[uid].Favorita
	Dados.marcarAlterado(j)
	return true, p.Pecas[uid].Favorita and "Favoritada" or "Removida dos favoritos"
end

function Acoes.Equipar(j: Player, p: Perfil, uid: any): (boolean, string)
	if type(uid) ~= "string" then
		return false, "Peça inválida."
	end
	local inst = p.Pecas[uid]
	local dados = inst and Pecas.obter(inst.Id)
	if not inst or not dados then
		return false, "Peça não encontrada."
	end
	local slotAntes, roboAntes = slotEquipado(p, uid)
	if roboAntes and roboAntes.Pecas == p.Robo then
		return false, "Já equipada."
	end
	-- cada peça é UMA unidade: se já está em outro robô, não dá para usar aqui (só peças de sobra)
	if roboAntes and slotAntes then
		return false, "Essa peça já está em uso em " .. tostring(roboAntes.Nome) .. "."
	end
	p.Robo[dados.Slot] = uid
	Dados.marcarAlterado(j)
	for _, f in Dados.aoEquipar do
		task.spawn(f, j)
	end
	return true, dados.Nome .. " equipada!"
end

function Acoes.Remover(j: Player, p: Perfil, slot: any): (boolean, string)
	if type(slot) ~= "string" or not p.Robo[slot] then
		return false, "Nada equipado nesse slot."
	end
	p.Robo[slot] = nil
	Dados.marcarAlterado(j)
	return true, "Peça devolvida à mochila."
end

-- ===== Robôs =====
-- escolhe qual robô editar na Oficina (e que luta nas batalhas)
function Acoes.SelecionarRobo(j: Player, p: Perfil, i: any): (boolean, string)
	if type(i) ~= "number" or not p.Robos[i] then
		return false, "Robô inválido."
	end
	p.RoboAtual = i
	p.Robo = p.Robos[i].Pecas
	Dados.marcarAlterado(j)
	return true, p.Robos[i].Nome
end

-- novo robô vazio (só o esqueleto): monte com as peças na Oficina
function Acoes.CriarRobo(j: Player, p: Perfil): (boolean, string)
	if #p.Robos >= p.EspacosRobo then
		return false, "Sem espaço para robôs! Compre mais na Loja (Robux)."
	end
	local n = #p.Robos + 1
	p.Robos[n] = { Id = novoUid(), Nome = "Robô " .. n, Pecas = {}, Ativo = false }
	p.RoboAtual = n
	p.Robo = p.Robos[n].Pecas
	Dados.marcarAlterado(j)
	return true, "Robô " .. n .. " criado!"
end

-- liga/desliga o robô ajudando (segue o jogador e quebra tonéis junto)
function Acoes.AtivarRobo(j: Player, p: Perfil, i: any): (boolean, string)
	if type(i) ~= "number" or not p.Robos[i] then
		return false, "Robô inválido."
	end
	local r = p.Robos[i]
	if not r.Ativo and not Pecas.completo(r.Pecas) then
		return false, "Monte cabeça, tronco, braços e pernas para este robô ajudar."
	end
	r.Ativo = not r.Ativo
	Dados.marcarAlterado(j)
	return true, r.Ativo and (r.Nome .. " vai te ajudar!") or (r.Nome .. " descansando.")
end

-- desmonta um robô (as peças voltam para a mochila). Sempre sobra pelo menos 1.
function Acoes.ExcluirRobo(j: Player, p: Perfil, i: any): (boolean, string)
	if type(i) ~= "number" or not p.Robos[i] or #p.Robos <= 1 then
		return false, "Não dá para desmontar o último robô."
	end
	table.remove(p.Robos, i)
	p.RoboAtual = math.clamp(p.RoboAtual, 1, #p.Robos)
	p.Robo = p.Robos[p.RoboAtual].Pecas
	Dados.marcarAlterado(j)
	return true, "Robô desmontado. As peças voltaram para a mochila."
end

-- ===== Mochilas-ímã =====
local function aplicarIma(j: Player, p: Perfil)
	j:SetAttribute("ImaId", p.ImaEquipado)
	for _, f in Dados.aoTrocarIma do
		task.spawn(f, j)
	end
end
Dados.aplicarIma = aplicarIma

function Acoes.ComprarIma(j: Player, p: Perfil, id: any): (boolean, string)
	local m = type(id) == "string" and Config.ima(id) or nil
	if not m or m.Id ~= id then
		return false, "Ímã inválido."
	end
	if p.Imas[id] then
		return false, "Você já tem esse ímã."
	end
	if p.Dinheiro < m.Preco then
		return false, "Dinheiro insuficiente."
	end
	p.Dinheiro -= m.Preco
	p.Imas[id] = true
	p.ImaEquipado = id -- já equipa
	aplicarIma(j, p)
	Dados.marcarAlterado(j)
	for _, f in Dados.aoComprar do
		task.spawn(f, j)
	end
	return true, m.Nome .. " comprado e equipado!"
end

function Acoes.EquiparIma(j: Player, p: Perfil, id: any): (boolean, string)
	if type(id) ~= "string" or not p.Imas[id] then
		return false, "Você não tem esse ímã."
	end
	p.ImaEquipado = id
	aplicarIma(j, p)
	Dados.marcarAlterado(j)
	return true, Config.ima(id).Nome .. " equipado!"
end

-- usado pela loja de Robux
function Dados.adicionarEspacoRobo(j: Player, n: number)
	local p = perfis[j]
	if not p then
		return
	end
	p.EspacosRobo = math.min(Config.Robos.MaxEspacos, p.EspacosRobo + n)
	Dados.marcarAlterado(j)
end

local ultimaAcao: { [Player]: number } = {}

Dados.Acoes = Acoes

function Dados.iniciar()
	local function entrar(j: Player)
		if perfis[j] then
			return
		end
		local p, salvavel = carregar(j)
		if not j.Parent then
			return
		end
		if not p then
			p = criarPerfil()
			salvavel = false
			Dados.notificar(j, "Evento", { Icone = "⚠️", Titulo = "Não foi possível carregar seu progresso. Nada desta sessão será salvo.", Duracao = 8 })
		end
		naoSalvar[j] = not salvavel or nil
		perfis[j] = p
		aplicarIma(j, p :: Perfil)
		j:SetAttribute("PerfilCarregado", true)
		Dados.marcarAlterado(j)
		for _, f in Dados.aoCarregar do
			task.spawn(f, j, p :: Perfil)
		end
	end
	Players.PlayerAdded:Connect(entrar)
	for _, j in Players:GetPlayers() do
		task.spawn(entrar, j)
	end
	Players.PlayerRemoving:Connect(function(j)
		if perfis[j] then
			Dados.salvar(j, true)
		end
		perfis[j] = nil
		ultimaAcao[j] = nil
		sujo[j] = nil
		naoSalvar[j] = nil
	end)
	-- salvamento automático (também renova a trava de sessão)
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for _, j in Players:GetPlayers() do
				if perfis[j] then
					task.spawn(Dados.salvar, j)
				end
			end
		end
	end)
	-- servidor fechando: salva todo mundo em paralelo e espera terminar
	game:BindToClose(function()
		local pendentes = 0
		for _, j in Players:GetPlayers() do
			if perfis[j] then
				pendentes += 1
				task.spawn(function()
					Dados.salvar(j, true)
					pendentes -= 1
				end)
			end
		end
		local t0 = os.clock()
		while pendentes > 0 and os.clock() - t0 < (RunService:IsStudio() and 8 or 25) do
			task.wait(0.1)
		end
	end)

	-- Atalho de TESTE só no Studio: ServerStorage.DevDarDinheiro:Invoke(jogador, valor).
	-- Não existe no jogo publicado (RunService:IsStudio() é falso lá).
	if game:GetService("RunService"):IsStudio() then
		local dev = Instance.new("BindableFunction")
		dev.Name = "DevDarDinheiro"
		dev.OnInvoke = function(j: Player, valor: number)
			Dados.adicionarDinheiro(j, valor)
			return perfis[j] and perfis[j].Dinheiro
		end
		dev.Parent = game:GetService("ServerStorage")
		local devPeca = Instance.new("BindableFunction")
		devPeca.Name = "DevDarPeca" -- ServerStorage.DevDarPeca:Invoke(jogador, idDaPeca)
		devPeca.OnInvoke = function(j: Player, id: string)
			return Dados.adicionarPeca(j, id)
		end
		devPeca.Parent = game:GetService("ServerStorage")
	end

	Remotos.PedirDados.OnServerInvoke = function(j)
		local p = perfis[j]
		return p and snapshot(p) or nil
	end

	Remotos.AcaoInventario.OnServerInvoke = function(j, acao, arg)
		local agora = os.clock()
		if ultimaAcao[j] and agora - ultimaAcao[j] < 0.15 then
			return false, "Devagar!"
		end
		ultimaAcao[j] = agora
		local p = perfis[j]
		local fn = type(acao) == "string" and (Acoes :: any)[acao]
		if not p or not fn then
			return false, "Ação inválida."
		end
		return fn(j, p, arg)
	end
end

return Dados
