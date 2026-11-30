--!strict
-- Cria todos os RemoteEvents/RemoteFunctions em ReplicatedStorage.Remotos (um único lugar).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local pasta = Instance.new("Folder")
pasta.Name = "Remotos"

local function evento(nome: string): RemoteEvent
	local r = Instance.new("RemoteEvent")
	r.Name = nome
	r.Parent = pasta
	return r
end

local function funcao(nome: string): RemoteFunction
	local r = Instance.new("RemoteFunction")
	r.Name = nome
	r.Parent = pasta
	return r
end

local Remotos = {
	-- coleta
	PedirColeta = evento("PedirColeta"),
	EstadoIma = evento("EstadoIma"),
	SucataPuxada = evento("SucataPuxada"),
	-- dados / HUD
	DadosJogador = evento("DadosJogador"), -- servidor -> cliente: snapshot do perfil
	Notificar = evento("Notificar"), -- servidor -> cliente: (tipo, dados)
	AcaoInventario = funcao("AcaoInventario"), -- cliente -> servidor: (acao, arg) -> (ok, mensagem)
	PedirDados = funcao("PedirDados"), -- cliente -> servidor: snapshot inicial
	-- batalha
	IniciarBatalha = funcao("IniciarBatalha"), -- (modo, dificuldade, indiceRobo) -> (ok, estado|mensagem)
	AcaoBatalha = evento("AcaoBatalha"), -- cliente -> servidor: Atacar / Esquivar / Habilidade
	InputBatalha = evento("InputBatalha"), -- cliente -> servidor: (x, z, bloqueando) ~20x/s
	EstadoBatalha = evento("EstadoBatalha"), -- servidor -> cliente: eventos + estado
	SairBatalha = evento("SairBatalha"), -- cliente -> servidor: desistir
	-- PvP global
	ProcurarPartida = funcao("ProcurarPartida"), -- (modo, indiceRobo) -> (ok, msg)
	CancelarBusca = evento("CancelarBusca"),
	StatusBusca = evento("StatusBusca"), -- servidor -> cliente: { Estado = Procurando|Achou|Cancelado|Erro, ... }
	VoltarLobby = evento("VoltarLobby"), -- arena -> volta para um servidor público
	-- robô companheiro
	RoboGolpe = evento("RoboGolpe"), -- servidor -> todos: (jogador, sucataGrande, { Dano, Quebrou, Fraco, Mao, Pos })
	MandarRobo = evento("MandarRobo"),
	Teleportar = evento("Teleportar"), -- cliente -> servidor: (areaId) HUB ou zona múltipla de 5 liberada
	CompraRobuxTeste = evento("CompraRobuxTeste"), -- só no Studio: produto sem ID -- cliente -> servidor: (tonel) o jogador clicou num tonel
}

pasta.Parent = ReplicatedStorage

return Remotos
