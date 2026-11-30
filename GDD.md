# ÍMÃ! — Game Design Document (GDD)

**Versão:** 1.0 — Documento-base para protótipo e desenvolvimento  
**Data:** 17/11/2026  
**Plataforma:** Roblox  
**Gênero:** Aventura, coleta, coleção, montagem de robôs e combate tático por turnos  
**Câmera:** Terceira pessoa, 3D  
**Público pretendido:** Jogadores de Roblox que gostam de progressão, exploração, coleção, personalização e competição

> **Status deste documento:** este GDD consolida as decisões já discutidas e transforma as ideias em uma proposta de implementação coerente. Os números de economia, atributos, probabilidades e combate são valores iniciais de balanceamento, não verdades definitivas. Devem ser medidos e ajustados durante os testes. As artes de HUD e mapas desenhadas pelo criador são as referências visuais oficiais e devem prevalecer sobre qualquer descrição genérica deste documento.

---

## 1. Visão geral

### 1.1. Premissa

Em **ÍMÃ!**, o jogador explora regiões repletas de sucata, utiliza um equipamento magnético para atrair objetos, encontra peças mecânicas e usa essas peças para montar robôs personalizados. Depois, coloca suas criações à prova em batalhas táticas contra máquinas controladas pelo jogo e, futuramente, contra outros jogadores.

O jogo combina dois desejos de progressão:

1. **Progresso de exploração:** conseguir dinheiro, aprimorar o ímã, ampliar a capacidade de coleta e desbloquear regiões novas.
2. **Progresso de coleção e combate:** encontrar peças, montar robôs com combinações diferentes, desenvolver habilidades e vencer batalhas.

O objetivo é que o jogador sempre tenha algo interessante para fazer: coletar por alguns minutos, procurar uma peça específica, experimentar uma combinação de robô, cumprir uma missão ou disputar uma batalha.

### 1.2. Fantasia central do jogador

O jogador é um explorador de depósitos, ferros-velhos e instalações abandonadas. Seu equipamento de coleta é um ímã grande e característico, acoplado a uma mochila. A sucata encontrada não é apenas lixo: ela contém componentes que podem ser reaproveitados para construir máquinas de combate.

A fantasia desejada é: **encontrar algo aparentemente inútil, descobrir que aquilo pode ser valioso e transformar peças perdidas em um robô próprio.**

### 1.3. Pilares de design

1. **Coleta satisfatória:** atração magnética legível, animações físicas convincentes, efeitos sonoros metálicos e recompensas frequentes.
2. **Descoberta e coleção:** peças com aparência, atributos e raridades diferentes; regiões com coleções próprias.
3. **Expressão pessoal:** o jogador constrói robôs visualmente distintos, em vez de simplesmente escolher um personagem pronto.
4. **Combate com decisões:** atributos importam, mas a escolha de atacar, defender, carregar energia e usar habilidades também deve decidir partidas.
5. **Progressão constante:** sessões curtas precisam render alguma recompensa, enquanto áreas, coleções, robôs e ranking oferecem objetivos de longo prazo.
6. **Acessibilidade:** controles e interface devem funcionar em computador, celular e tablet, sem depender de comandos difíceis.

### 1.4. Referências de estrutura

O projeto pode aprender com padrões comuns em experiências bem-sucedidas do Roblox, sem copiar seus temas ou sistemas literalmente:

- Simuladores de mineração e coleta: atividade central simples, dinheiro recorrente, melhorias visíveis e desbloqueio de novas zonas.
- Jogos de pets e coleção: raridades, descoberta de itens, coleção incompleta, recompensas de eventos e objetivos de longo prazo.
- Jogos de batalha por turnos: seleção clara de ações, leitura das capacidades do adversário e evolução estratégica.
- Jogos de aventura e exploração: regiões reconhecíveis, marcos visuais e descobertas que incentivam o jogador a avançar.

O diferencial de ÍMÃ! é a conexão entre esses sistemas: **a coleta encontra as peças; as peças formam o robô; o robô participa das batalhas; as batalhas e a progressão desbloqueiam novas possibilidades de coleta e coleção.**

---

## 2. Ciclo principal de jogo

O ciclo central é:

1. Explorar uma região.
2. Apontar a área magnética para sucatas.
3. Segurar o comando de coleta e atrair objetos.
4. Receber dinheiro automaticamente pela sucata comum.
5. Encontrar ocasionalmente uma peça de robô ou uma sucata especial.
6. Levar as peças à oficina e organizar a coleção.
7. Montar ou melhorar um robô.
8. Participar de uma batalha PvE ou PvP.
9. Receber XP, dinheiro, baús ou recompensas de batalha.
10. Melhorar equipamentos, desbloquear regiões e repetir o ciclo com novos objetivos.

### 2.1. Recompensa em diferentes escalas

- **Segundos:** objetos sendo atraídos, efeitos, sons e dinheiro aumentando.
- **Minutos:** encontrar uma peça, concluir uma missão ou comprar uma melhoria.
- **Sessão:** conseguir dinheiro suficiente para uma compra importante, completar uma atividade ou vencer várias batalhas.
- **Longo prazo:** completar coleções, montar diferentes robôs, alcançar arenas superiores, participar de temporadas e exibir criações.

O jogo não deve exigir que o jogador fique conectado por longos períodos para sentir que avançou.

---

## 3. Mundo, exploração e regiões

### 3.1. Direção geral do mundo

O mundo é 3D, explorável e apresentado em terceira pessoa. A direção de arte é **low-poly polida**, com modelos bem trabalhados, materiais, iluminação, sombras, partículas e detalhes suficientes para que o resultado não pareça rudimentar.

A atmosfera mistura aventura, exploração e ambientes industriais abandonados. Cada região deve ser visualmente reconhecível e ter seus próprios objetos de sucata, composição de recursos, sons e oportunidades de encontrar peças.

### 3.2. Mapas desenhados pelo criador

**Os mapas e desenhos de layout produzidos pelo criador são a fonte oficial de verdade visual e espacial.** Este GDD não deve substituir, reinterpretar ou redesenhar esses mapas.

Quando as imagens forem adicionadas ao projeto, guardar preferencialmente em:

```text
assets/
  references/
    maps/
      map_world_overview.png
      map_area_01.png
      map_area_02.png
      map_area_03.png
      map_area_04.png
      map_area_05.png
```

Os nomes acima são sugestões de organização. Caso os desenhos tenham outros nomes, conservar os nomes reais e atualizar este índice. Se algum desenho for conceitual e não estiver em escala, tratar como referência de composição, não como planta técnica.

**Instrução para implementação:** antes de construir ou alterar o layout de uma região, consultar os desenhos fornecidos pelo criador. Não criar caminhos, prédios, pontos de interesse ou conexões que contradigam essas referências sem autorização explícita.

### 3.3. Regiões da primeira versão planejada

A visão inicial inclui cinco regiões. A primeira versão jogável deve começar com apenas uma região funcional; as demais entram em etapas posteriores.

| Ordem | Região | Custo de desbloqueio inicial | Identidade e conteúdo proposto |
|---|---|---:|---|
| 1 | Ferro-velho | Grátis | Área inicial, sucata básica, máquinas quebradas e peças de baixa raridade. |
| 2 | Depósito industrial | $1.000 | Equipamentos, chapas, engrenagens e maior presença de sucata incomum. |
| 3 | Estaleiro abandonado | $5.000 | Componentes navais, motores, estruturas pesadas e peças mecânicas melhores. |
| 4 | Usina desativada | $20.000 | Máquinas industriais, cabos, baterias e oportunidades de encontrar itens raros. |
| 5 | Cemitério de máquinas | $75.000 | Grandes carcaças, equipamentos especiais e maior potencial de encontrar peças de alta raridade. |

Os custos são valores-base para o primeiro balanceamento. A região seguinte deve parecer uma conquista, mas não pode exigir uma quantidade excessiva de repetição. O jogador deve poder escolher entre investir em melhorias do ímã ou economizar para desbloquear a próxima região.

### 3.4. Conteúdo regional

Cada região deve ter:

- conjunto próprio de modelos de sucata;
- distribuição própria de valores e raridades;
- peças que possam ser encontradas exclusivamente ou com maior frequência nela;
- objetos grandes ou pontos de interesse;
- ambientação sonora e visual própria;
- uma ou mais missões associadas;
- pontos de surgimento e coleta distribuídos para evitar aglomeração excessiva.

Não é necessário criar dezenas de regiões antes de validar o ciclo principal. A arquitetura deve permitir adicionar novas regiões sem reescrever o sistema de coleta.

### 3.5. Objetos especiais e eventos

Além das sucatas comuns, podem existir:

- **Sucatas raras brilhantes:** objetos visualmente destacados, com recompensa maior ou chance elevada de fornecer peças.
- **Sucatas gigantes:** carcaças e máquinas maiores que exigem um nível mínimo de força magnética ou um equipamento melhor.
- **Quedas de sucata:** eventos locais em que um tubo, guindaste ou mecanismo libera objetos para vários jogadores coletarem.
- **Eventos temporários:** chuva de sucata, aparecimento de uma máquina especial ou conjunto temático de objetos.

Eventos devem ser oportunidades adicionais, não a única forma de obter itens fundamentais.

---

## 4. Sistema de coleta magnética

### 4.1. Equipamento do personagem

O personagem carrega uma mochila com um ímã grande acoplado. O ímã se curva para cima e ultrapassa a cabeça do personagem, criando uma silhueta marcante, inspirada na forma de um peixe-diabo-negro/peixe-pescador, mas reinterpretada como equipamento mecânico.

A forma final do modelo deve seguir a referência visual aprovada pelo criador.

### 4.2. Controles e comportamento

- O jogador mantém pressionado o botão de coleta para ativar o ímã.
- A área de atração aparece no chão à frente do personagem.
- A área é circular, vermelha e semitransparente, com aproximadamente 60% de transparência.
- A posição e a direção da área acompanham a mira/direção para a qual o jogador está olhando.
- O jogador controla a coleta apontando para os objetos; não é uma atração automática em 360 graus ao redor do personagem.
- Objetos elegíveis dentro da área começam a se mover em direção ao ímã.
- A sucata comum é convertida automaticamente em dinheiro ao ser coletada.
- Peças de robô encontradas são adicionadas ao inventário de peças, desde que haja capacidade disponível.

### 4.3. Feedback da coleta

A coleta deve ser uma das experiências mais satisfatórias do jogo. Incluir:

- movimento dos objetos em trajetória curva ou levemente irregular até o ímã;
- aceleração perceptível ao se aproximarem do equipamento;
- pequenos efeitos de partículas e faíscas quando apropriado;
- sons metálicos variados, com variação conforme o tamanho/material do objeto;
- feedback visual de dinheiro recebido;
- feedback especial quando uma peça é encontrada;
- diferenciação visual e sonora para sucatas raras;
- limite de objetos simultâneos em animação para manter desempenho.

Os objetos não devem simplesmente desaparecer de longe. A trajetória de atração precisa ser legível e dar a sensação de que o jogador realmente puxou os itens.

### 4.4. Tipos de recompensa da coleta

**Sucata comum:** converte-se automaticamente em dinheiro. Não ocupa espaço no inventário.

**Peças de robô:** são guardadas no inventário de peças. Não são convertidas automaticamente em dinheiro.

**Sucata especial:** objeto de maior valor ou evento especial. Pode conceder dinheiro elevado, uma chance especial de peça ou outra recompensa definida para o evento.

### 4.5. Melhorias do ímã

O ímã tem três atributos aprimoráveis:

| Melhoria | Efeito |
|---|---|
| Alcance | Aumenta o raio da área magnética. |
| Força | Permite atrair objetos mais pesados e reduz o tempo necessário para puxá-los. |
| Velocidade | Aumenta a velocidade com que os objetos se deslocam até o ímã. |

Valores de referência para um primeiro protótipo:

| Nível | Alcance de referência | Multiplicador de velocidade de atração | Custo para o próximo nível |
|---|---:|---:|---:|
| 1 | 12 studs | 1,00x | $100 |
| 2 | 14 studs | 1,15x | $250 |
| 3 | 16 studs | 1,30x | $600 |
| 4 | 19 studs | 1,50x | $1.200 |
| 5 | 22 studs | 1,75x | $2.500 |
| 6 | 26 studs | 2,00x | Máximo inicial |

A força deve ser balanceada por classes de peso dos objetos. Por exemplo, itens leves podem ser coletados desde o começo; objetos grandes podem exigir força de nível 3 ou superior. Não permitir que um objeto bloqueie a coleta de todos os demais.

Cada melhoria deve ter representação visual no equipamento sempre que possível: componentes adicionais, bobinas, luzes, cabos ou efeitos. Não é necessário remodelar completamente o item em cada nível.

### 4.6. Surgimento de sucata

Os objetos surgem em pontos de spawn definidos no mapa, em montes ou mecanismos próprios da região. O sistema deve:

- manter uma quantidade controlada de objetos ativos;
- repor objetos conforme são coletados;
- evitar spawn dentro de paredes, sob o mapa ou em locais inacessíveis;
- distribuir objetos para que jogadores não precisem disputar o mesmo ponto o tempo todo;
- respeitar o tema e a tabela de recursos da região.

A implementação pode usar pontos de spawn e tabelas de recursos por região. A lógica de spawn deve ser independente do modelo visual de cada objeto.

---

## 5. Economia

### 5.1. Moeda principal

A moeda principal é o **dinheiro**, exibido com o símbolo `$` na interface. A maior parte da sucata comum é convertida automaticamente em dinheiro no momento da coleta.

Não criar várias moedas na primeira versão. Moedas adicionais só devem ser consideradas quando houver uma função clara que não possa ser bem representada pelo dinheiro principal.

### 5.2. Valores iniciais por classe de sucata

| Classe de sucata | Recompensa inicial |
|---|---:|
| Comum | $1–3 |
| Incomum | $5–8 |
| Rara | $15–25 |
| Épica | $50–80 |
| Lendária | $150–250 |
| Objeto especial grande | $300–600 |

O valor exato dentro da faixa pode variar por modelo, tamanho ou região. A tabela deve ficar em configuração centralizada, não espalhada em scripts diferentes.

### 5.3. Economia entre áreas

Os custos de desbloqueio sugeridos são:

- Ferro-velho: grátis.
- Depósito industrial: $1.000.
- Estaleiro abandonado: $5.000.
- Usina desativada: $20.000.
- Cemitério de máquinas: $75.000.

Os ganhos médios por minuto devem crescer ao avançar de região. Ainda assim, uma área anterior deve continuar útil para completar coleções, cumprir missões ou procurar peças específicas.

### 5.4. Loja

A loja oferece:

1. Melhorias do ímã.
2. Peças de robôs disponíveis para compra direta.
3. Veículos e melhorias de veículos, quando implementados.

Proposta para o catálogo:

- alguns itens básicos ficam permanentemente disponíveis;
- uma seleção complementar pode mudar em intervalos definidos;
- itens rotativos devem indicar claramente o tempo restante;
- a compra direta não deve depender de sorte;
- não esconder o custo real ou as características de um item.

A loja pode ser acessada por interface e, no mundo, por um vendedor/NPC para reforçar a personalidade do cenário.

### 5.5. Venda de peças

Peças indesejadas podem ser vendidas por dinheiro. O valor de revenda deve ser inferior ao preço de compra e variar com raridade e atributos.

Regras de segurança de inventário:

- peças equipadas em um robô não podem ser vendidas sem confirmação;
- peças marcadas como favoritas ficam protegidas contra venda rápida;
- a confirmação deve mostrar o nome, a raridade e o valor recebido;
- venda em massa deve permitir filtrar por raridade e manter peças favoritas.

### 5.6. Baús e recompensas aleatórias

Baús podem ser obtidos gratuitamente em missões, eventos, batalhas e marcos de progressão. Podem conter dinheiro ou peças de várias raridades.

A primeira versão deve evitar compra de baús ou tentativas aleatórias com Robux. Qualquer futura monetização aleatória precisa passar por revisão específica das regras vigentes da Roblox e das exigências de divulgação e elegibilidade aplicáveis.

### 5.7. Ritmo e proteção contra azar

Meta inicial de experiência: durante coleta ativa, o jogador deve encontrar uma peça comum ou incomum em média a cada **2–4 minutos**. Isso é uma meta de teste, não uma garantia por jogador.

Usar uma proteção contra sequências muito longas sem recompensa: quanto mais tempo de coleta ativa sem encontrar uma peça, maior pode ficar a chance de um encontro de peça. A proteção deve reiniciar após uma peça ser obtida e não deve favorecer contas paradas ou exploração automática.

A frequência real deve ser medida por telemetria: tempo médio até a primeira peça, peças por minuto, distribuição de raridade e proporção de jogadores que passam longos períodos sem recompensa.

---

## 6. Peças de robô e inventário

### 6.1. Fontes de obtenção

As peças podem ser obtidas por:

1. Drops durante a coleta magnética.
2. Sucatas especiais brilhantes ou objetos raros.
3. Compra direta na loja.
4. Recompensas de batalhas e baús gratuitos.
5. Eventos e recompensas de temporada.
6. Cópia de uma peça elegível do robô adversário em determinadas vitórias PvP, conforme as regras da seção de recompensas.

**Não existe crafting obrigatório de peças.** O jogador encontra, compra, recebe ou troca peças; não precisa combinar materiais em uma receita para fabricar cada componente.

### 6.2. Raridades

As raridades iniciais são:

1. Comum.
2. Incomum.
3. Rara.
4. Épica.
5. Lendária.

A raridade pode influenciar atributos, complexidade visual, efeitos e disponibilidade. Não deve ser o único indicador de qualidade competitiva: peças de raridade inferior podem ter utilidade em estratégias específicas.

### 6.3. Taxas de raridade para protótipo

A distribuição abaixo é uma hipótese inicial para os **drops de peças**, não para o surgimento de sucatas comuns:

| Raridade da peça | Chance inicial dentro de um drop de peça |
|---|---:|
| Comum | 55% |
| Incomum | 27% |
| Rara | 13% |
| Épica | 4% |
| Lendária | 1% |
| **Total** | **100%** |

A região pode aplicar modificadores de elegibilidade ou de peso, mas deve preservar uma chance compreensível e auditável. Uma peça exclusiva de região não deve aparecer em áreas onde não faz sentido encontrá-la.

### 6.4. Capacidade

A sucata comum não ocupa inventário. Apenas peças físicas ocupam capacidade.

Proposta inicial:

- mochila pessoal: 10 peças (decisão do criador em 17/11/2026; o valor anterior era 20);
- melhorias de mochila: 30, 45 e 60 espaços;
- armazenamento da oficina: separado da mochila e sem limite prático no protótipo;
- trator magnético: capacidade inicial de 60 peças transportadas, com possíveis melhorias futuras.

Quando a mochila estiver cheia, o jogador continua recebendo dinheiro por sucata comum, mas não recebe novas peças até liberar espaço ou enviar peças ao armazenamento da oficina. A interface deve avisar antes de atingir o limite.

### 6.5. Inventário e organização

O inventário precisa permitir:

- filtrar por slot, raridade e nome;
- ordenar por raridade, atributos ou data de obtenção;
- comparar uma peça com a peça equipada;
- marcar favoritas;
- vender peças;
- enviar peças para armazenamento da oficina;
- equipar peças diretamente na oficina.

A oficina guarda a coleção e as configurações de robôs. A mochila representa a capacidade de transporte durante a exploração; não deve limitar permanentemente a coleção total do jogador.

---

## 7. Robôs e customização

### 7.1. Conceito

O jogador constrói seus próprios robôs equipando peças em slots fixos. O sistema deve permitir uma coleção extensa de peças e várias configurações de robôs, sem exigir geração procedural de modelos.

A inspiração de customização é a liberdade de montar componentes em um personagem, como em jogos de criação de criaturas, mas com um sistema técnico mais simples, modular e previsível.

### 7.2. Slots

O robô possui cinco slots principais:

| Slot | Função predominante |
|---|---|
| Cabeça | Velocidade, precisão, leitura e habilidades. |
| Tronco | Vida e defesa. |
| Braços | Ataque e tipo de golpe. Um componente representa o conjunto de braços. |
| Pernas | Velocidade e resistência. Um componente representa o conjunto de pernas. |
| Núcleo especial | Define a habilidade especial ou característica exclusiva do robô. |

Acessórios visuais, armaduras adicionais e ferramentas podem ser adicionados futuramente, mas não fazem parte da configuração obrigatória inicial.

### 7.3. Atributos principais

O sistema começa com cinco atributos:

| Atributo | Descrição |
|---|---|
| Vida | Quantidade de dano que o robô consegue suportar. |
| Ataque | Potência dos ataques e golpes. |
| Defesa | Redução do dano recebido. |
| Velocidade | Determina a prioridade de ação e pode influenciar efeitos ligados à iniciativa. |
| Energia | Capacidade máxima de energia usada nas habilidades especiais. |

Evitar adicionar muitos atributos no começo. Novos atributos só devem existir se oferecerem decisões de montagem relevantes e forem fáceis de explicar ao jogador.

### 7.4. Atributos por peça

Cada peça possui:

- identificador único;
- nome e descrição;
- slot compatível;
- raridade;
- modelo visual;
- atributos positivos e, quando necessário, desvantagens;
- tipo de dano ou resistência, se aplicável;
- habilidade associada, quando aplicável;
- região ou fonte de obtenção;
- valor de compra e revenda, se aplicável.

Exemplos ilustrativos:

| Peça | Slot | Efeito proposto |
|---|---|---|
| Braços hidráulicos | Braços | +12 Ataque; golpe físico. |
| Cabeça de radar | Cabeça | +8 Velocidade; melhora leitura tática. |
| Tronco blindado | Tronco | +30 Vida e +10 Defesa; menor velocidade. |
| Pernas leves | Pernas | +15 Velocidade; menor resistência. |
| Núcleo elétrico | Núcleo | Habilidade de pulso elétrico. |

Os valores finais dependem de testes. Uma peça deve ter pontos fortes e fracos ou uma função estratégica reconhecível. Não criar peças em que uma opção seja claramente superior em todos os atributos.

### 7.5. Habilidades e identidade das peças

- Braços podem definir ataques básicos ou modificadores de ataque.
- Cabeças podem oferecer efeitos de precisão, iniciativa ou leitura.
- Troncos podem oferecer proteção ou recuperação.
- Pernas podem melhorar iniciativa ou resistir a determinados efeitos.
- Núcleos definem a habilidade especial principal.

Na primeira versão, cada robô pode ter dois ataques básicos disponíveis, uma ação defensiva e uma habilidade especial do núcleo. Habilidades adicionais podem ser desbloqueadas pela progressão de combate, sem ultrapassar um conjunto pequeno de opções ativas.

### 7.6. Oficina e encaixe modular

A tela de customização deve exibir:

- robô 3D no centro;
- rotação de 360 graus e zoom;
- categorias de slots;
- lista de peças disponíveis para o slot selecionado;
- raridade, atributos e descrição da peça;
- comparação com a peça atualmente equipada;
- controles para equipar e remover.

Ao equipar uma peça, executar uma animação de encaixe de aproximadamente **0,5 segundo**, acompanhada por efeito visual e som metálico de encaixe.

### 7.7. Requisitos técnicos dos modelos

As peças devem ser modelos modulares. Cada modelo precisa ter:

- ponto de encaixe consistente (`Attachment`) para seu slot;
- orientação e escala padronizadas;
- geometria otimizada para Roblox;
- `WeldConstraint` ou solução equivalente para prender a peça ao corpo;
- origem/pivô previsível;
- identificador de configuração associado aos dados da peça.

A aparência não deve depender de gerar modelos por script em tempo real. O sistema de montagem deve escolher modelos já preparados e encaixá-los nos pontos definidos.

### 7.8. Robôs salvos

O jogador pode guardar várias configurações de robô. Para o protótipo, permitir pelo menos **3 configurações salvas**. A coleção de peças é independente das configurações; a mesma peça não pode estar equipada em duas configurações ativas ao mesmo tempo caso o sistema trate cada peça como uma unidade única. Uma opção futura é permitir duplicatas físicas do mesmo item.

---

## 8. Combate (tempo real — decisão do criador em 18/11/2026)

> **Mudança de design:** o combate passou a ser **em tempo real com física** (o jogador controla o robô na arena), substituindo os turnos descritos abaixo. Continuam valendo: atributos (Vida, Ataque, Defesa, Velocidade, Energia), fórmula de dano (8.6), habilidades do núcleo (8.7, adaptadas a tempo real), IA com dificuldade (8.9/8.10) e recompensas (11). Regras atuais: andar na plataforma; ataque leve em combo de 3 (o 3º quebra a defesa e arremessa); segurar para bloquear (-70% de dano, só de frente); esquiva com invencibilidade curta; energia enche com o tempo e ao acertar; golpes empurram (robôs com mais vida são mais pesados); **cair da plataforma = derrota**; duração de 90 s, depois vence a maior % de vida. A simulação roda no servidor (Shared/Combate.luau) e é a mesma para PvE e PvP. O texto original abaixo fica como histórico.

### (histórico) Combate por turnos

### 8.1. Objetivo do combate

O combate deve premiar leitura do adversário, escolha de ações e montagem inteligente. Equipamentos e atributos fazem diferença, mas não podem garantir vitória automaticamente.

A primeira versão implementa combate PvE. O sistema deve ser preparado para PvP futuro, mas matchmaking global, clãs e batalhas em equipe não são prioridade do protótipo.

### 8.2. Estrutura de batalha

- Formato inicial: 1 contra 1.
- Cada robô possui pontos de vida e energia.
- Uma rodada corresponde a uma ação de cada combatente.
- A batalha dura no máximo 7 rodadas completas.
- A batalha termina antes se a vida de um dos robôs chegar a zero.
- Se ambos continuarem vivos após a sétima rodada, vence quem tiver maior percentual de vida restante. Se houver empate exato, a partida termina empatada.

### 8.3. Ordem de ação

O robô com maior Velocidade age primeiro em cada rodada. Empates são resolvidos por sorteio simples no início da batalha e a ordem permanece alternada/estável, salvo efeito explícito que altere iniciativa.

No protótipo, os jogadores/NPCs escolhem ações em turnos alternados. A seleção simultânea e oculta pode ser avaliada numa atualização posterior, depois de o combate básico estar estável.

### 8.4. Ações básicas

| Ação | Efeito inicial |
|---|---|
| Atacar | Executa o ataque básico do robô. Gera 1 ponto de energia. |
| Defender | Reduz em 50% o próximo dano recebido antes do próximo turno do próprio robô. Gera 1 ponto de energia. |
| Carregar energia | Recupera 2 pontos de energia. Não causa dano. |
| Habilidade especial | Ativa a habilidade do núcleo, consumindo a energia exigida por ela. |

Energia máxima inicial: **5 pontos**. O custo de cada habilidade especial deve ficar entre 2 e 4 pontos, conforme seu impacto. Energia não pode ultrapassar o limite máximo.

### 8.5. Tipos de dano

Começar com três categorias:

- **Físico:** golpes, socos, lâminas e impactos mecânicos. Usa a fórmula padrão de dano.
- **Elétrico:** pode causar dano e efeitos temporários, como reduzir velocidade ou energia.
- **Explosivo:** dano mais alto ou com parte do dano ignorando defesa, mas com custo, recarga ou condição de uso.

Não implementar um sistema de dezenas de elementos. Cada tipo deve ser visual e mecanicamente compreensível.

### 8.6. Fórmula inicial de dano

Usar uma fórmula percentual simples para impedir que defesa elevada torne o robô invulnerável:

```text
DanoFinal = max(1, floor(DanoBase * 100 / (100 + DefesaEfetiva)))
```

O dano base é calculado pelo Ataque do atacante multiplicado pelo coeficiente da ação/ataque. Habilidades podem aplicar modificadores próprios, limitados e documentados.

Exemplo inicial:

- ataque básico: coeficiente 1,00;
- golpe pesado: coeficiente 1,50, com custo de energia ou condição;
- defesa: reduz o dano final recebido em 50% uma única vez;
- habilidade elétrica: dano base menor, com efeito temporário de velocidade.

A fórmula e coeficientes são pontos de partida. Registrar dano causado, duração das batalhas, frequência de vitórias e uso de ações para balanceamento.

### 8.7. Habilidades iniciais propostas

| Habilidade | Efeito proposto | Custo inicial |
|---|---|---:|
| Sobrecarga | Aumenta o próximo ataque em 50%. | 2 energia |
| Escudo magnético | Reduz o próximo dano recebido em 70%. | 3 energia |
| Pulso elétrico | Causa dano elétrico e reduz a Velocidade inimiga em 20% por uma rodada. | 3 energia |
| Reparação | Recupera 15% da vida máxima. | 4 energia |
| Golpe pesado | Causa dano físico com coeficiente 1,50. | 3 energia |

Esses efeitos não devem ser equipados todos ao mesmo tempo. O núcleo define a habilidade especial principal; as habilidades desbloqueadas pelo nível de combate podem oferecer opções de configuração, respeitando limites de equilíbrio.

### 8.8. Condições e efeitos temporários

Efeitos temporários precisam indicar claramente:

- duração em rodadas;
- atributo afetado;
- intensidade;
- possibilidade de acumular ou não.

Como regra inicial, efeitos idênticos não acumulam; uma nova aplicação renova a duração ou substitui a intensidade, conforme a habilidade. Evitar efeitos que tirem o controle do jogador por vários turnos.

### 8.9. Inteligência artificial PvE

O NPC deve escolher ações de acordo com estado de vida, energia e situação tática. Regras iniciais simples:

1. Se estiver em risco de ser derrotado e tiver defesa disponível, avaliar defender.
2. Se tiver energia suficiente e uma habilidade for vantajosa, usar a habilidade.
3. Se a energia estiver baixa e atacar não for claramente melhor, carregar.
4. Caso contrário, atacar.

Criar personalidades de IA posteriormente: agressiva, defensiva, técnica e imprevisível. A dificuldade deve alterar a qualidade das decisões, não apenas multiplicar atributos sem limite.

### 8.10. Dificuldade PvE

A força do oponente considera:

- atributos e raridade do robô do jogador;
- progresso/nivel de combate;
- região ou nível do desafio;
- sequência e desempenho recente, quando necessário.

O NPC deve ser próximo do poder do jogador, mas oferecer variações. Para batalhas mais difíceis, o jogo deve mostrar a dificuldade ou o risco antes de iniciar.

Recompensas de batalhas fáceis e repetidas contra o mesmo conteúdo podem sofrer redução temporária para evitar farming infinito. A redução não deve tornar o PvE inútil.

---

## 9. Progressão do jogador

### 9.1. Nível geral

O jogador recebe XP geral ao:

- coletar sucata;
- descobrir novas regiões;
- encontrar peças pela primeira vez;
- concluir missões;
- completar objetivos e eventos.

O nível geral desbloqueia funcionalidades, missões, regiões e possibilidades de personalização. Não deve ser a principal fonte de poder de combate.

### 9.2. Nível de combate

O jogador recebe XP de combate ao participar de batalhas, com maior recompensa por desafios adequados e vitórias.

O nível de combate pode desbloquear:

- novas habilidades disponíveis para configuração;
- desafios PvE mais difíceis;
- acesso a modos de batalha;
- recompensas cosméticas e marcos de progressão.

O nível de combate não deve conceder aumentos brutos excessivos de ataque ou vida, pois isso prejudicaria o equilíbrio entre jogadores.

### 9.3. Missões

Incluir missões diárias e semanais, por exemplo:

- coletar 500 unidades de sucata;
- encontrar 3 peças;
- visitar uma região específica;
- atrair 10 objetos grandes;
- vencer 2 batalhas;
- usar uma habilidade 5 vezes;
- testar um tipo de robô ou equipamento.

As missões devem incentivar diferentes sistemas sem obrigar o jogador a jogar de uma única maneira. Recompensas: dinheiro, XP, baús gratuitos e, ocasionalmente, peças.

### 9.4. Arenas e classificação

As arenas representam a progressão competitiva, não apenas o nível geral.

Divisões propostas:

1. Ferro.
2. Bronze.
3. Prata.
4. Ouro.
5. Platina.
6. Diamante.

A classificação deve usar uma pontuação de rating. Faixas iniciais sugeridas para protótipo:

| Divisão | Rating |
|---|---:|
| Ferro | 0–499 |
| Bronze | 500–799 |
| Prata | 800–1.099 |
| Ouro | 1.100–1.399 |
| Platina | 1.400–1.699 |
| Diamante | 1.700+ |

O rating sobe com vitórias e cai com derrotas. Os valores exatos ganhos/perdidos dependem do rating dos adversários e devem ser definidos no sistema competitivo.

### 9.5. Temporadas

- Temporadas planejadas com duração mensal.
- Adicionar peças, skins, efeitos, temas e missões sazonais.
- Manter histórico de conquistas e ranking permanente.
- Usar um ajuste parcial do rating sazonal em vez de apagar completamente todo o progresso do jogador.
- Recompensas sazonais devem ser principalmente cosméticas ou de coleção, evitando vantagem competitiva exclusiva e impossível de recuperar.

---

## 10. Modos de jogo e matchmaking

### 10.1. Modos previstos

| Modo | Disponibilidade | Objetivo |
|---|---|---|
| Treinamento | Primeira versão | Ensinar controles, ações e regras sem pressão. |
| PvE | Primeira versão | Batalhar contra máquinas e obter XP/recompensas. |
| PvP casual 1v1 | Depois do protótipo | Enfrentar jogadores sem foco principal em ranking. |
| PvP competitivo 1v1 | Depois do casual | Subir de arena e disputar classificação. |
| Desafio a amigos | Depois do PvP básico | Convidar alguém para uma partida. |
| 2v2 e 3v3 | Futuro | Batalhas em equipe. |
| Clãs e guerras 5v5, 10v10 ou 20v20 | Futuro distante | Competição coletiva em larga escala. |

### 10.2. Matchmaking

O matchmaking PvP deve buscar adversários globalmente, não apenas jogadores presentes no mesmo servidor público.

Princípios:

- competitivo: rating é o critério principal; poder do robô atua como proteção contra desequilíbrios extremos;
- casual: priorizar partidas rápidas e diferença de poder razoável;
- ampliar gradualmente a faixa de busca se o tempo de espera aumentar;
- impedir que o jogador manipule o poder do robô para conseguir adversários fáceis;
- tratar desconexões e abandono com regras claras;
- usar filas e servidores reservados quando a implementação global for desenvolvida.

A arquitetura pode utilizar os serviços da Roblox adequados para filas temporárias, reserva e teleporte entre servidores. Esse sistema só deve ser implementado depois de o combate local estar estável.

### 10.3. Proteção de iniciantes

- Introduzir o jogador a PvE antes de oferecer pressão competitiva.
- Evitar colocar jogadores novos contra veteranos.
- Considerar partidas de colocação antes de definir uma classificação competitiva.
- Permitir treino sem perda de rating.

---

## 11. Recompensas de batalha

### 11.1. PvE

Vitórias PvE podem conceder:

- XP de combate;
- dinheiro;
- progresso de missões;
- baús gratuitos em desafios específicos;
- peças em desafios de maior dificuldade.

As recompensas devem ser proporcionais à dificuldade. Derrotas podem conceder uma pequena quantidade de XP de participação ou nenhum progresso, conforme resultado dos testes.

### 11.2. PvP e escolha do vencedor

A proposta distintiva de recompensa PvP é permitir que o vencedor escolha entre:

**Opção A — Copiar uma peça:** receber uma cópia de uma peça elegível equipada no robô usado pelo adversário. O perdedor mantém sua peça original; a vitória não remove itens do inventário dele.

**Opção B — Abrir um baú:** receber uma recompensa aleatória gratuita, que pode conter dinheiro ou uma peça de raridade variada.

Essa escolha deve ser apresentada ao vencedor após a batalha, com as possíveis recompensas explicadas claramente.

### 11.3. Proteção contra exploração

Para evitar farming entre contas alternativas ou produção infinita de cópias:

- somente peças equipadas no robô utilizado naquela batalha podem ser elegíveis;
- uma mesma dupla de jogadores não deve gerar repetidamente recompensas completas em partidas consecutivas;
- vitórias combinadas, partidas muito curtas ou padrões suspeitos podem ser sinalizados;
- limitar a quantidade de recompensas obtidas contra o mesmo adversário em uma janela de tempo;
- peças exclusivas de evento ou de recompensa especial podem ser excluídas da cópia;
- não remover a peça original do perdedor;
- não conceder recompensa de cópia em partidas de treino.

As regras exatas de limite devem ser implementadas no servidor e ajustadas com telemetria.

### 11.4. Derrota

O jogador derrotado não perde peças nem dinheiro do inventário. No competitivo, perde rating e pode cair de divisão. A derrota deve ser apresentada como oportunidade de melhoria, não como punição destrutiva.

---

## 12. Veículos

### 12.1. Trator magnético

O jogador pode comprar um pequeno trator modificado com um ímã. Ele oferece:

- velocidade de locomoção maior;
- área de coleta maior;
- capacidade de transporte de peças maior;
- visual e efeitos próprios.

O trator não é obrigatório. O jogador que prefere andar a pé deve poder competir na coleta com melhorias da mochila e do ímã pessoal.

### 12.2. Balanceamento

O trator oferece conveniência e eficiência de deslocamento, não acesso exclusivo a peças ou recompensas fundamentais.

As vantagens devem ser compensadas por custo e/ou limitações próprias. Não criar regiões em que seja impossível progredir sem possuir o veículo.

### 12.3. Implementação

Veículos entram depois de a coleta a pé estar divertida e estável. Primeiro implementar movimentação e coleta do personagem; depois adaptar o sistema ao veículo sem duplicar toda a lógica de coleta.

---

## 13. Social e comunidade

Funcionalidades previstas para etapas posteriores:

- coleta cooperativa;
- troca de peças entre jogadores;
- clãs/equipes;
- exibição de robôs;
- visita à oficina de outros jogadores;
- competições e eventos comunitários;
- desafios a amigos.

Trocas devem ter confirmação dupla, resumo dos itens de cada lado e proteção contra alteração no último instante. Itens favoritos ou bloqueados não devem ser oferecidos acidentalmente.

A exposição de robôs deve permitir que outros jogadores visualizem a configuração e a aparência, sem revelar dados privados da conta.

---

## 14. Interface e experiência do usuário

### 14.1. Referências visuais oficiais do criador

O criador já desenhou propostas próprias para HUD e mapas. Essas imagens devem ser incorporadas ao projeto e tratadas como referência oficial. Este GDD descreve a função das interfaces, mas **não substitui os desenhos existentes**.

Organização sugerida:

```text
assets/
  references/
    hud/
      hud_main.png
      hud_workshop.png
      hud_inventory.png
      hud_shop.png
      hud_battle.png
    maps/
      map_world_overview.png
      map_area_01.png
      map_area_02.png
      map_area_03.png
      map_area_04.png
      map_area_05.png
```

Os nomes são exemplos. Quando o criador fornecer os arquivos, atualizar os caminhos para os nomes reais. Caso haja versões diferentes, marcar claramente qual é a versão aprovada.

**Regra para o desenvolvimento com IA:** não inventar uma nova HUD, não redesenhar os mapas e não substituir as referências do criador por imagens geradas. Primeiro estudar as imagens fornecidas; depois implementar sua estrutura e comportamento. Se algum elemento estiver ilegível ou ausente, registrar a dúvida em vez de inventar uma solução que altere o conceito.

### 14.2. HUD principal

A HUD deve permitir que o jogador acompanhe, sem esconder o mundo:

- dinheiro;
- nível geral e progresso de XP;
- capacidade da mochila de peças;
- estado da coleta magnética;
- missão/objetivo atual;
- acesso a inventário, robôs, loja e mapa.

A distribuição, estilo, cores, ícones e posição dos elementos devem seguir o desenho do criador.

### 14.3. Oficina

Funções necessárias:

- visualizar e girar o robô;
- aplicar zoom;
- selecionar slot;
- ver peças disponíveis;
- comparar atributos;
- equipar e remover peças;
- salvar configurações;
- ver raridade, descrição e habilidade.

A organização visual segue a arte de oficina criada pelo usuário, quando fornecida.

### 14.4. Loja

Funções necessárias:

- navegar por categorias;
- visualizar item, preço e descrição;
- comprar melhorias;
- comparar níveis;
- visualizar itens rotativos e tempo restante, se houver;
- confirmar compras importantes.

### 14.5. Batalha

Funções necessárias:

- mostrar os dois robôs;
- exibir vida e energia;
- indicar turno e ordem de ação;
- apresentar ações disponíveis e seus custos;
- explicar efeitos ativos;
- mostrar histórico curto dos acontecimentos;
- indicar claramente vitória, derrota ou empate e as recompensas.

### 14.6. Inventário

Funções necessárias:

- grade de peças;
- filtros e ordenação;
- informação de raridade e slot;
- comparação de atributos;
- marcação de favoritos;
- venda e armazenamento;
- avisos de capacidade.

### 14.7. Acessibilidade e dispositivos

A interface deve adaptar-se a computador, celular e tablet. Não depender apenas de hover ou botão direito do mouse. Áreas de toque devem ter tamanho adequado. O jogador deve conseguir coletar, navegar no inventário, montar robôs e selecionar ações de batalha em tela sensível ao toque.

---

## 15. Direção de arte e áudio

### 15.1. Arte

- 3D estilizado, low-poly polido.
- Modelos com silhuetas reconhecíveis e detalhes suficientes para transmitir qualidade.
- Regiões industriais e de exploração com identidades próprias.
- Robôs modulares visualmente distintos.
- Efeitos de raridade perceptíveis, sem excesso de brilho na tela.
- Leitura clara entre sucata comum, sucata especial e peças de robô.

A aparência final deve respeitar as referências desenhadas e aprovadas pelo criador.

### 15.2. Áudio

Prioridades sonoras:

- sucata sendo puxada;
- encaixe metálico de peças;
- descoberta de item raro;
- compra e melhoria;
- montagem do robô;
- ataques físicos, elétricos e explosivos;
- vitória, derrota e conclusão de missão;
- ambientação própria de cada região.

Os sons precisam ter variação e não podem se tornar repetitivos ou excessivamente altos durante sessões longas. Oferecer controles de volume separados para música, efeitos e interface.

---

## 16. Monetização

### 16.1. Princípio

A monetização deve combinar cosméticos e conveniência sem tornar o combate competitivo dependente de Robux. O jogador gratuito precisa conseguir coletar, montar um robô viável, progredir e competir.

### 16.2. Itens monetizáveis possíveis

- skins de robôs e peças;
- cores, materiais e efeitos magnéticos;
- animações de vitória e emotes;
- skins e acessórios para o trator;
- decorações de oficina;
- efeitos visuais de ataques;
- slots extras para configurações salvas;
- expansões de conveniência, desde que não sejam necessárias para progredir.

### 16.3. O que evitar

- vender poder de combate direto de forma dominante;
- vender peças exclusivas muito superiores;
- criar vantagens pagas incontornáveis no matchmaking;
- vender baús/giros aleatórios sem revisão das políticas aplicáveis da Roblox;
- criar pressão excessiva por tempo limitado ou sistemas que punam o jogador por não pagar.

---

## 17. Dados, persistência e integridade

### 17.1. Dados que precisam ser salvos

O perfil do jogador deve incluir, no mínimo:

- dinheiro;
- nível geral e XP;
- nível de combate e XP;
- regiões desbloqueadas;
- níveis de melhorias do ímã;
- melhorias de mochila;
- inventário de peças e quantidades;
- peças favoritas/bloqueadas;
- configurações de robôs salvas;
- veículo e melhorias, quando implementados;
- rating, divisão e histórico sazonal;
- progresso de missões;
- configurações de áudio e interface relevantes.

### 17.2. Autoridade do servidor

O servidor deve validar ações importantes. O cliente não pode decidir sozinho:

- quanto dinheiro recebeu;
- se uma peça foi obtida;
- se uma compra foi válida;
- se uma região foi desbloqueada;
- quais atributos o robô possui;
- o resultado de uma batalha;
- qual recompensa deve ser entregue.

A coleta deve validar distância, área de atração, elegibilidade do objeto e frequência de requisições. Compras, trocas e recompensas devem ser processadas pelo servidor.

### 17.3. Proteção contra exploração

- limitar frequência de eventos remotos;
- validar distância e estado do personagem;
- validar propriedade e disponibilidade dos itens;
- impedir duplicação de peças e dinheiro;
- impedir recompensa PvP repetida entre as mesmas contas;
- salvar operações importantes de forma segura;
- registrar eventos suspeitos para análise.

### 17.4. Desempenho

A coleta pode envolver muitos objetos e efeitos. O sistema deve limitar a quantidade de itens físicos ativos e animações simultâneas, reutilizar efeitos quando apropriado e evitar cálculos desnecessários a cada frame.

A lógica de recompensa deve ser separada da apresentação visual. Se uma animação for simplificada por desempenho, a recompensa deve continuar correta.

---

## 18. Métricas de teste e balanceamento

Não assumir que os valores deste documento estão perfeitos. Medir a experiência real.

### 18.1. Coleta e economia

- tempo até o primeiro dinheiro recebido;
- tempo até a primeira peça;
- peças obtidas por minuto de coleta ativa;
- distribuição das raridades;
- dinheiro por minuto em cada região;
- tempo médio para comprar cada melhoria;
- tempo médio para desbloquear cada região;
- porcentagem de jogadores que ficam sem espaço na mochila.

### 18.2. Robôs e combate

- duração média das batalhas;
- taxa de vitória por combinação de peças;
- frequência de uso de cada ação;
- habilidades mais e menos utilizadas;
- diferenças de vitória por raridade;
- proporção de partidas encerradas por limite de rodadas;
- diferença de desempenho entre jogadores com robôs semelhantes.

### 18.3. Retenção e experiência

- quantos jogadores completam o tutorial;
- quantos fazem a primeira melhoria;
- quantos encontram uma primeira peça;
- quantos montam o primeiro robô;
- quantos concluem uma primeira batalha;
- quais atividades são abandonadas;
- quais missões e áreas são mais visitadas.

Usar essas métricas para decidir se o jogo está lento, rápido, confuso ou desequilibrado.

---

## 19. Escopo de desenvolvimento

### 19.1. Protótipo jogável — prioridade máxima

O primeiro protótipo deve validar o ciclo principal com o menor conjunto de sistemas possível.

**Conteúdo obrigatório:**

1. Uma região inicial funcional, seguindo o mapa do criador.
2. Movimentação e câmera em terceira pessoa.
3. Equipamento magnético do personagem.
4. Área vermelha que acompanha a mira.
5. Coleta de sucata com animação e áudio.
6. Conversão de sucata em dinheiro.
7. Drops de algumas peças.
8. Inventário simples de peças.
9. Cinco slots de robô, com poucas peças de teste.
10. Oficina para equipar e remover componentes.
11. Combate PvE 1v1 por turnos.
12. Recompensa de XP e dinheiro por batalha.
13. Salvamento básico dos dados do jogador.

### 19.2. Primeira versão expandida

Depois de validar o protótipo:

- cinco regiões;
- tabelas de recursos específicas por região;
- economia e melhorias completas do ímã;
- expansão da mochila;
- mais peças e raridades;
- coleção e configurações de robôs;
- missões diárias e semanais;
- loja de peças;
- desafios PvE de dificuldade variável;
- interface revisada com as artes do criador.

### 19.3. Atualizações posteriores

- trator magnético;
- eventos temporários;
- PvP casual 1v1;
- PvP competitivo e matchmaking global;
- temporadas;
- trocas;
- exposição de robôs;
- coleta cooperativa;
- 2v2 e 3v3;
- clãs e guerras de clãs.

### 19.4. Ordem recomendada de implementação

| Etapa | Sistema | Critério de conclusão |
|---|---|---|
| 1 | Projeto-base, personagem e câmera | O jogador se move de forma estável na região inicial. |
| 2 | Sucatas e spawn | Objetos aparecem em pontos válidos e podem ser coletados. |
| 3 | Ímã e atração | Área acompanha a mira; sucata se desloca corretamente até o ímã. |
| 4 | Dinheiro e HUD | Cada objeto coletado concede a recompensa correta e atualiza a interface. |
| 5 | Drops e inventário | Peças são obtidas, armazenadas e exibidas corretamente. |
| 6 | Modelos modulares | Peças encaixam nos slots sem deformar ou deslocar o robô incorretamente. |
| 7 | Oficina | Jogador equipa, remove e salva combinações. |
| 8 | Combate PvE | Ações, dano, energia, IA e condições de vitória funcionam. |
| 9 | Progressão e salvamento | XP, missões básicas e dados persistem entre sessões. |
| 10 | Polimento e testes | O ciclo coletar → montar → batalhar → evoluir é divertido e estável. |

### 19.5. Fora do escopo do primeiro protótipo

- matchmaking global;
- clãs e guerras em larga escala;
- batalhas 2v2/3v3;
- trading entre jogadores;
- dezenas de regiões;
- sistema complexo de crafting;
- dezenas de atributos e tipos de dano;
- monetização baseada em sorte;
- veículos antes da coleta a pé estar validada.

---

## 20. Critérios gerais de qualidade

Uma funcionalidade só deve ser considerada concluída quando:

1. Funciona em uma sessão real no Roblox Studio, não apenas em código escrito.
2. Foi testada em multiplayer quando envolver estado compartilhado.
3. Não permite duplicar dinheiro, peças ou recompensas por chamadas repetidas.
4. Apresenta feedback visual e sonoro adequado.
5. Funciona com controles de computador e celular, quando aplicável.
6. Salva e recupera os dados corretamente, quando envolver persistência.
7. Não quebra funcionalidades já testadas.
8. Está organizada em módulos com nomes e responsabilidades claros.

---

## 21. Orientações para Claude Code e ferramentas de IA

Este GDD é o documento-mestre de design. A IA deve usá-lo como referência, mas não deve tentar construir o jogo inteiro em uma única execução.

### 21.1. Regras de trabalho

- Ler este GDD antes de implementar uma funcionalidade.
- Consultar as artes de HUD e mapas fornecidas pelo criador antes de modificar interfaces ou cenários.
- Implementar uma etapa por vez.
- Antes de editar arquivos, verificar o estado atual do projeto e identificar scripts existentes.
- Não substituir sistemas inteiros sem explicar o motivo e verificar dependências.
- Não inventar mecânicas, valores ou telas que contradigam este documento.
- Quando uma decisão estiver ausente, propor uma solução pequena e marcar como hipótese, em vez de assumir que foi aprovada.
- Não criar sistemas futuros antes de concluir os requisitos do protótipo.
- Após cada etapa, testar no Roblox Studio e relatar arquivos alterados, comportamento implementado e testes realizados.
- Preferir soluções modulares e configuráveis; valores de economia, drops, dano e progressão devem ficar em módulos de configuração.

### 21.2. Fluxo esperado por tarefa

1. Ler o pedido específico e as seções relevantes do GDD.
2. Inspecionar o projeto e identificar o que já existe.
3. Apresentar um plano curto da alteração.
4. Implementar somente o escopo autorizado.
5. Verificar erros e dependências.
6. Testar no Studio ou explicar claramente o teste que precisa ser executado pelo criador.
7. Resumir o que foi alterado e o que ainda falta.

### 21.3. Hierarquia de referências

Em caso de divergência, seguir esta ordem:

1. Instrução explícita mais recente do criador.
2. Arte ou desenho aprovado pelo criador para o sistema correspondente.
3. Decisões marcadas como definidas neste GDD.
4. Valores iniciais e hipóteses deste GDD.
5. Sugestões da IA.

Não tratar uma sugestão da IA como decisão oficial sem aprovação do criador.

---

## 22. Decisões e itens que ainda exigem validação

O documento apresenta uma base completa para começar a implementação, mas alguns detalhes precisam de teste prático. Isso não impede o início do protótipo.

| Item | Base definida neste GDD | O que validar em teste |
|---|---|---|
| Valores de sucata | Faixas por raridade | Ganho médio por minuto e ritmo de desbloqueio. |
| Preços das regiões | $1.000, $5.000, $20.000 e $75.000 | Tempo real para alcançar cada região. |
| Melhorias magnéticas | Três atributos e seis níveis de referência | Se alcance, força e velocidade são perceptivelmente diferentes. |
| Frequência de peças | Meta de uma peça comum/incomum a cada 2–4 min | Se a frequência mantém interesse sem inundar o inventário. |
| Drops de raridade | 55/27/13/4/1% | Se raras e lendárias são desejáveis sem parecer impossíveis. |
| Atributos dos robôs | Vida, ataque, defesa, velocidade e energia | Se cada slot tem impacto e há combinações viáveis. |
| Fórmula de dano | Fórmula percentual documentada | Duração e equilíbrio das batalhas. |
| Habilidades | Cinco habilidades iniciais sugeridas | Custos, efeitos e taxa de uso. |
| Capacidade de inventário | 10 inicial; melhorias até 60 | Frequência de retorno à oficina e frustração por falta de espaço. |
| Recompensa PvP por cópia | Copiar peça elegível sem remover original | Proteções contra contas alternativas e farming. |
| Interface e mapas | Desenhos do criador são oficiais | Integrar os arquivos reais e ajustar responsividade. |

**Regra:** não atrasar o protótipo tentando resolver perfeitamente todos os números. Começar com os valores definidos, medir a experiência e ajustar de forma controlada.

---

## 23. Resumo executivo

**ÍMÃ!** é um jogo de aventura e coleção no Roblox em que o jogador explora regiões industriais, utiliza um grande ímã para coletar sucata, encontra peças e monta robôs modulares para batalhas táticas por turnos.

O primeiro objetivo de desenvolvimento é provar que o ciclo **coletar → encontrar peças → montar robô → batalhar → evoluir** é divertido. O protótipo começa com uma região, coleta magnética, dinheiro, drops, inventário, oficina modular e combate PvE. Depois, o projeto cresce para cinco regiões, mais peças, progressão, PvP, temporadas, veículos e recursos sociais.

A identidade visual e os layouts desenhados pelo criador são referências oficiais. A IA deve implementá-los, não substituí-los. Os valores numéricos deste GDD são uma base inicial de balanceamento e devem ser refinados por meio de testes reais.

**Princípio central de produção:** construir pouco, testar de verdade, corrigir e só então expandir.
