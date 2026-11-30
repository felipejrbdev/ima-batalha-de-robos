--!strict
-- Música de fundo: uma faixa durante o jogo e outra dentro da oficina, com troca direta.
-- Toca no grupo de som "Musica" (a opção Música das Configurações liga/desliga esse grupo).

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")

local MUSICA_JOGO = "rbxassetid://78930692610591"
local MUSICA_OFICINA = "rbxassetid://112704321508240"
local VOLUME = 0.78 -- 0,35 + 7 dB (x2,24)

local jogador = Players.LocalPlayer

local grupo = SoundService:FindFirstChild("Musica") :: SoundGroup?
if not grupo then
	local g = Instance.new("SoundGroup")
	g.Name = "Musica"
	g.Volume = 0.6
	g.Parent = SoundService
	grupo = g
end

local function faixa(nome: string, id: string): Sound
	local s = Instance.new("Sound")
	s.Name = nome
	s.SoundId = id
	s.Looped = true
	s.Volume = 0
	s.SoundGroup = grupo
	s.Parent = SoundService
	return s
end

local jogo = faixa("MusicaJogo", MUSICA_JOGO)
local oficina = faixa("MusicaOficina", MUSICA_OFICINA)

-- troca direta, sem transição
local function tocar(entra: Sound, sai: Sound)
	sai:Pause() -- pausa (não para): ao voltar, continua de onde estava
	entra.Volume = VOLUME
	if not entra.IsPlaying then
		entra:Play()
	end
end

local function atualizar()
	if jogador:GetAttribute("NaOficina") then
		tocar(oficina, jogo)
	else
		tocar(jogo, oficina)
	end
end

jogador:GetAttributeChangedSignal("NaOficina"):Connect(atualizar)
atualizar()
