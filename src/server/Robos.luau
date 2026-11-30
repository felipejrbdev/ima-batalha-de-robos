--!strict
-- Robô COMPANHEIRO no servidor (a parte que precisa ser autoridade).
-- • Publica no Player os robôs AJUDANTES (atributo RobosAtivos = JSON com peças e "capenga" de cada).
--   Mais robôs ajudando = dano somado = tonel quebra mais rápido. Cada cliente desenha os robôs
--   de todos localmente a partir disso (sem custo de rede por quadro).
-- • TONÉIS: o jogador CLICA num tonel (de qualquer distância) e o robô vai até ele e soca até QUEBRAR —
--   mesmo que o jogador se afaste. Só para se o jogador clicar em OUTRO tonel ou se o tonel quebrar.
--   Ao quebrar, todas as sucatas voam sozinhas até o dono e o robô volta correndo (o cliente faz ele
--   correr mais rápido quanto mais longe estiver).
-- • Cada tonel exige ataque mínimo do robô (ForcaMin): fraco demais = CLANG e desiste.
-- O servidor decide alvo (Player.AlvoRobo), ritmo e dano; avisa todos com RoboGolpe.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Combate = require(ReplicatedStorage.Shared.Combate)
local Dados = require(script.Parent.Dados)
local Remotos = require(script.Parent.Remotos)
local Sucatas = require(script.Parent.Sucatas)
local Coleta = require(script.Parent.Coleta)
local Missoes = require(script.Parent.Missoes)

local Robos = {}

local rng = Random.new()
local CFG = Config.SucataGrande

type Estado = {
	Alvo: Model?,
	ProxGolpe: number,
	Mao: number,
	PosRobo: Vector3?, -- estimativa de onde o robô está (para o tempo de chegada)
	Ignorar: { [Model]: number }, -- tonéis fortes demais (ignora por um tempo)
	TentativasFracas: number,
	UltimoAvisoFraco: number,
}
local estados: { [Player]: Estado } = {}

local function estadoDe(j: Player): Estado
	local e = estados[j]
	if not e then
		e = { Alvo = nil, ProxGolpe = 0, Mao = 1, PosRobo = nil, Ignorar = setmetatable({}, { __mode = "k" }) :: any, TentativasFracas = 0, UltimoAvisoFraco = 0 }
		estados[j] = e
	end
	return e
end

-- peças (ids) de um robô
local function pecasDoRobo(p: any, r: any): { [string]: string }
	local t = {}
	for slot, uid in r.Pecas do
		local inst = uid and p.Pecas[uid]
		if inst then
			t[slot] = inst.Id
		end
	end
	return t
end

-- 0 = robô todo trocado, 1 = só peças do kit inicial (bem capenga)
local function capenga(pecas: { [string]: string }): number
	local n = 0
	for slot, id in Pecas.KitInicial do
		if pecas[slot] == id then
			n += 1
		end
	end
	return n / 4
end

local function ataqueDe(pecas: { [string]: string }): number
	local ids = {}
	for _, id in pecas do
		table.insert(ids, id)
	end
	return Combate.BASE.Ataque + (Pecas.somar(ids).Ataque or 0)
end

-- robôs que estão ajudando (Ativo), com peças, capenga e ataque
local function ajudantes(p: any): { any }
	local l = {}
	for i, r in p.Robos do
		local pecas = pecasDoRobo(p, r)
		if r.Ativo and Pecas.completo(pecas) then -- exoesqueleto (faltando peça) não ajuda
			table.insert(l, { Indice = i, Id = r.Id, Pecas = pecas, Capenga = capenga(pecas), Ataque = ataqueDe(pecas) })
		end
	end
	return l
end

-- os clientes desenham os robôs ajudantes a partir deste atributo (JSON)
local HttpService = game:GetService("HttpService")
local function publicar(j: Player, p: any)
	local l = {}
	for _, a in ajudantes(p) do
		table.insert(l, { Id = a.Id, Pecas = a.Pecas, Capenga = a.Capenga })
	end
	local json = HttpService:JSONEncode(l)
	if j:GetAttribute("RobosAtivos") ~= json then
		j:SetAttribute("RobosAtivos", json)
	end
end

local function alvoValor(j: Player): ObjectValue
	local v = j:FindFirstChild("AlvoRobo") :: ObjectValue?
	if not v then
		local novo = Instance.new("ObjectValue")
		novo.Name = "AlvoRobo"
		novo.Parent = j
		v = novo
	end
	return v :: ObjectValue
end

local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function soltarAlvo(j: Player, e: Estado)
	e.Alvo = nil
	e.TentativasFracas = 0
	alvoValor(j).Value = nil
end

-- tempo para o robô chegar (mesma corrida do cliente: rápido quando longe, freia perto)
local function tempoChegada(dist: number): number
	return math.clamp(math.log(math.max(dist, 5.6) / 5.6) / 2.5 + 0.45, 0.5, 3)
end

local function mirar(j: Player, e: Estado, m: Model, raiz: BasePart, agora: number)
	local de = e.PosRobo or raiz.Position
	e.Alvo = m
	e.TentativasFracas = 0
	e.ProxGolpe = agora + tempoChegada((plano(m:GetPivot().Position) - plano(de)).Magnitude)
	alvoValor(j).Value = m
end

local function passoJogador(j: Player, agora: number)
	local p = Dados.obter(j) :: any
	local char = j.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local e = estadoDe(j)
	if not p or not raiz then
		if e.Alvo then
			soltarAlvo(j, e)
		end
		return
	end
	local rz = raiz :: BasePart
	-- tonel atual sumiu (quebrado por outro robô, etc.)
	if e.Alvo and e.Alvo.Parent == nil then
		soltarAlvo(j, e)
	end
	local m = e.Alvo
	if not m then
		e.PosRobo = rz.Position -- sem tonel: o robô está com o dono
		return
	end
	if agora < e.ProxGolpe then
		return
	end
	-- soco!
	local pos = m:GetPivot().Position
	e.PosRobo = pos
	-- todos os robôs ajudando socam juntos: só contam os fortes o bastante (ForcaMin);
	-- o ritmo é o do mais capenga deles
	local lista = ajudantes(p)
	local forcaMin = (m:GetAttribute("ForcaMin") :: number?) or 0
	local ataque, capengaN, quem = 0, 0, {}
	for _, a in lista do
		if a.Ataque >= forcaMin then
			ataque += a.Ataque
			capengaN = math.max(capengaN, a.Capenga)
			table.insert(quem, a.Id)
		end
	end
	e.ProxGolpe = agora + CFG.IntervaloGolpe + (CFG.IntervaloGolpeCapenga - CFG.IntervaloGolpe) * capengaN
	e.Mao = 3 - e.Mao
	if #lista == 0 then
		soltarAlvo(j, e)
		Dados.notificar(j, "Evento", { Icone = "🤖", Titulo = "Nenhum robô ajudando! Ative um na Oficina.", Duracao = 3 })
		return
	end
	if ataque <= 0 then
		-- robô fraco demais: CLANG, nada de dano; depois de 2 tentativas desiste desse tonel
		e.TentativasFracas += 1
		Remotos.RoboGolpe:FireAllClients(j, m, { Fraco = true, Mao = e.Mao, Pos = pos })
		if e.TentativasFracas >= 2 then
			e.Ignorar[m] = agora + 12
			soltarAlvo(j, e)
			if agora - e.UltimoAvisoFraco > 15 then
				e.UltimoAvisoFraco = agora
				Dados.notificar(j, "BracosFracos", { Precisa = forcaMin })
			end
		end
		return
	end
	local dano = math.max(1, math.floor(ataque * rng:NextNumber(0.9, 1.1)))
	local vida = math.max(0, ((m:GetAttribute("Vida") :: number?) or 0) - dano)
	m:SetAttribute("Vida", vida)
	local quebrou = vida <= 0
	Remotos.RoboGolpe:FireAllClients(j, m, { Dano = dano, Quebrou = quebrou, Mao = e.Mao, Pos = pos, Robos = quem })
	if quebrou then
		soltarAlvo(j, e)
		local sucatas = Sucatas.quebrarGrande(m)
		Missoes.evento(j, "Quebrar", 1)
		-- as sucatas saltam do tonel e logo voam até o dono (com ou sem ímã)
		task.delay(0.35, function()
			if j.Parent then
				Coleta.puxarParaJogador(j, sucatas)
			end
		end)
	end
end

local function aoPersonagem(char: Model)
	local hum = char:WaitForChild("Humanoid", 10) :: Humanoid?
	if hum then
		hum.WalkSpeed = Config.Personagem.Velocidade
	end
end

function Robos.iniciar()
	-- publica as peças sempre que o perfil muda
	table.insert(Dados.aoAlterar, publicar)
	local function novoJogador(j: Player)
		alvoValor(j)
		j.CharacterAdded:Connect(aoPersonagem)
		if j.Character then
			task.spawn(aoPersonagem, j.Character)
		end
		local p = Dados.obter(j)
		if p then
			publicar(j, p)
		end
	end
	Players.PlayerAdded:Connect(novoJogador)
	for _, j in Players:GetPlayers() do
		novoJogador(j)
	end
	Players.PlayerRemoving:Connect(function(j)
		estados[j] = nil
	end)
	-- o jogador clicou num tonel: o robô vai até lá (de qualquer distância razoável)
	Remotos.MandarRobo.OnServerEvent:Connect(function(j: Player, tonel: any)
		if typeof(tonel) ~= "Instance" or not tonel:IsA("Model") or tonel.Parent ~= Sucatas.pastaGrandes() then
			return
		end
		if ((tonel:GetAttribute("Vida") :: number?) or 0) <= 0 then
			return
		end
		local raiz = j.Character and j.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not raiz or (plano(tonel:GetPivot().Position) - plano((raiz :: BasePart).Position)).Magnitude > CFG.AlcanceClique then
			return
		end
		local perfil = Dados.obter(j) :: any
		if not perfil or not perfil.ZonasDesbloqueadas[(tonel:GetAttribute("ZonaId") :: string?) or ""] then
			return
		end
		local e = estadoDe(j)
		if e.Alvo == tonel then
			return
		end
		e.Ignorar[tonel] = nil
		mirar(j, e, tonel, raiz :: BasePart, os.clock())
	end)
	local acumulado = 0
	RunService.Heartbeat:Connect(function(dt)
		acumulado += dt
		if acumulado < 0.1 then
			return
		end
		acumulado = 0
		local agora = os.clock()
		for _, j in Players:GetPlayers() do
			passoJogador(j, agora)
		end
	end)
end

return Robos
