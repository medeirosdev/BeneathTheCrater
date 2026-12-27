# BeneathTheCrater

Roguelike de dungeon em voxel feito em **Godot 4.8**.

Um meteoro caiu e matou metade do planeta. O impacto alterou o núcleo da Terra e a outra metade entrou numa era glacial.
Os sobreviventes se refugiaram dentro da própria cratera. Os andares mais fundos estão selados e são monitorados.
Poucos são escolhidos para descer e descobrir o que há no fundo. Você é um deles.

![Menu](capturas/menu.png)

## Como jogar
Precisa do Godot 4.8 (versão normal serve; não usa C#).
```bash
./jogar.sh          # Linux/macOS  (Windows: jogar.bat)
```
Na primeira vez, e sempre que um `git pull` trouxer scripts ou assets novos, o script importa os recursos sozinho (`godot --headless --path . --import`). Sem isso o Godot não conhece as classes novas e dá erro como `Identifier "GolpesArmas" not declared`. Rodando `godot .` direto depois de um pull, rode antes `godot --headless --path . --import`. Para forçar: `./jogar.sh --reimportar`.
Abre o menu: **Nova expedição** gera um andar aleatório, e **Expedição com seed** repete um mapa (números ou palavras viram seed).

| Comando | Ação |
|---|---|
| WASD | andar |
| Mouse | mira (andar de lado ou de costas é normal) |
| Clique esquerdo | golpe; o combo muda conforme a arma |
| Segurar o clique | golpe forte (com arco: puxar a corda) |
| Clique direito | guarda; no tempo certo, apara |
| Espaço | pulo (clique no ar = mergulho com onda de choque) |
| Shift | rolar com esquiva |
| C | agachar (passos mais silenciosos, inimigos te veem menos) |
| Q | alternar entre a arma da mão e a bolsa |
| F | arremessar a bolsa, que explode ativando os itens de dentro |
| R | beber um frasco de cura |
| 1-6 | barra de atalhos: consumíveis, armas e escudos (no inventário, o número põe o item no atalho) |
| Rodinha do mouse | zoom da câmera |
| G | arremessar o escudo |
| L | ligar/desligar o farol |
| T | co-op: pegar/largar a tocha do grupo |
| E | interagir: pegar, abrir baú, revirar corpo, sentar na fogueira |
| Tab / I | inventário |
| K | árvore de passivas (gasta almas) |
| M | mapa do andar |
| F1 | ajuda · Esc pausa |

No começo da expedição você escolhe a arma inicial: **arco** ou **espada**.

### Inventário
![Inventário](capturas/inventario.png)

À esquerda, o explorador em 3D vestindo o que está equipado (gira sozinho; arraste para girar). À direita:

- **Equipado:** bolsa, cabeça, pescoço e mão.
- **Dentro da bolsa:** o que entra no golpe da bolsa.
- **Mochila:** 18 espaços de reserva para gemas, armas e equipamentos extras. Equipamento trocado vai para cá; se a bolsa estiver cheia, o item que você pega também.

| Tecla | No inventário |
|---|---|
| E / Enter | usar ou equipar o item escolhido |
| T | passar entre bolsa e mochila |
| O | organizar (por tipo, raridade e poder) |
| Q | pôr a arma na mão |
| X | largar no chão |

## Exploração
Cada andar é gerado por seed e mostrado **uma sala por vez**, com transição nas portas. Ele tem de 12 a 16 salas em grade (mais nos andares fundos), com laços, uma entrada, um acampamento com o mercador e a **câmara do selo**, onde o chefe do bioma protege a descida.

Tipos de sala: salão, cripta congelada, salão alagado, caverna de cristal, ponte sobre o abismo, arena, forja, corredor, acampamento, **relicário** e câmara do selo. A descrição de cada sala é um dicionário no formato JSON ([`gerador_andar.gd`](scripts/gerador/gerador_andar.gd)), que o narrador local pode reescrever.

- **Relicários:** 1 ou 2 por andar, salas de recompensa **sem inimigos**, com baús de almas, um baú só de armas e às vezes uma gema.
- **Salas em breu:** ficam mais comuns quanto mais fundo. Nenhuma luz acesa: só o **farol do capacete**, que ilumina para onde você olha. Quando um bicho te vê, **os olhos dele acendem** no escuro. O sinalizador ilumina a sala inteira por 60 s.
- **Gelo fino:** em biomas gelados, pisar parado demais quebra o chão e você cai no andar de baixo.
- **Patrulhas** andam de sala em sala, e elevadores ativados levam de volta ao acampamento.

![Breu](capturas/breu.png)

| Salão alagado | Ponte sobre o abismo |
|---|---|
| ![Lago](capturas/sala_lago.png) | ![Ponte](capturas/sala_ponte.png) |
| **Cripta congelada** | **Câmara do selo** |
| ![Cripta](capturas/sala_cripta.png) | ![Escada](capturas/sala_escada.png) |

Ao morrer, o corpo e tudo que você carregava ficam na sala, e outro explorador desce pela corda. Dá para voltar e revirar o corpo.

### Biomas, inimigos e chefes
O bioma de cada andar sai da seed, dentro da camada daquela profundidade. Cada um tem decoração, perigos e inimigos próprios.

| Camada | Bioma | Inimigos | Chefe |
|---|---|---|---|
| 1 | Anel da Escarcha | Vigia Congelado, Cão-de-Geada, Carregador de Corrente, Goblins | O Carcereiro do Primeiro Selo |
| 1 | Ossuário Submerso | Afogado de Escafandro, Sanguessuga-Lanterna, Sacerdote da Maré, Eco Perdido | Leviatã da Cisterna |
| 2 | Floresta Pálida | Hospedeiro Esporulado, Louva-a-Deus de Raiz, Bolha-Mãe, Besouro-Cova | A Mãe Pálida |
| 2 | Minas de Brasa | Fundidor Cego, Rato-de-Escória, Autômato-Britadeira, Goblin Xamã | O Forjador da Fenda |
| 2 | Poço das Máquinas | Drone-Holofote, Soldador Corrompido, Torreta-Aranha, Operário-Sombra | Protocolo Selo-Zero |
| 3 | Jardim de Sal e Cristal | Mago de Gelo, Aranha de Cristal, Golem de Gelo, Rastejador de Gelo | A Rainha de Cristal |
| 3 | Abismo de Cinza | Olho do Abismo, Eco Perdido, Explorador Caído, Acólito do Meteoro | A Coisa do Abismo |

Perigos de sala: nuvens de esporos (roubam fôlego), água rasa (te deixa lento e barulhento), goteiras que derrubam estalactites e holofotes que disparam o alarme.

### Eventos do andar
De tempos em tempos (o primeiro vem perto dos 25 s, depois a cada 45-80 s) algo acontece no andar todo por 30-45 s. Cada bioma tem os seus mais prováveis, e cada evento também muda a tela.

| Evento | Efeito |
|---|---|
| Nevasca | geada nas bordas da tela, neblina; inimigos enxergam metade |
| Chuva | gotas na tela; a sala **alaga**, você fica lento e os passos chapinham |
| Tremor | a câmera treme e pedras caem do teto (sombra no chão antes) |
| Névoa densa | ninguém enxerga longe |
| Chuva de brasas | brasas caem em você **e** nos inimigos (queimam) |
| Aurora | a vida volta devagar |
| Maré de almas | cada morte rende o dobro de almas |

| Chuva | Nevasca | Chuva de brasas |
|---|---|---|
| ![Chuva](capturas/evento_chuva.png) | ![Nevasca](capturas/evento_nevasca.png) | ![Brasas](capturas/evento_brasas.png) |

### Fogueiras
Com **E** você senta em qualquer fogueira e recupera vida aos poucos, até 60% do máximo. Levar dano ou apertar Esc te levanta, e não dá para sentar em combate. Sentado, abre o menu de **gemas**. A fogueira do acampamento ainda permite o descanso completo (**R**): enche vida e frascos, mas os inimigos mortos voltam.

![Fogueira](capturas/fogueira.png)

### Passos e som
Os passos tocam quando o pé encosta no chão, alternando esquerdo e direito, e mudam com a superfície: pedra, neve, água, metal, terra e musgo, cristal ou cascalho. Correndo fazem mais barulho, agachado quase nenhum. Todos os sons são sintetizados por código em [`tools/gerar_sons.py`](tools/gerar_sons.py).

## A bolsa é a arma
O explorador ataca girando o saco por cima do ombro. **Tudo que vai dentro da bolsa muda o golpe:**

- **Armas** (espada, adaga, machado, martelo, lança, foice, picareta, cajado, maça): somam dano, crítico e alcance, e aparecem saindo da bolsa.
- **Essências:** Brasa Viva (queima), Cristal de Gelo (deixa lento e, no nível III, congela), Fragmento de Meteoro (explosão em área) e Lágrima do Abismo (rouba vida). Itens iguais sobem o nível.
- **Combinações:** Choque Térmico (fogo + gelo), Erupção (fogo + meteoro), Granizo (gelo + meteoro), Chama Faminta (abismo + fogo).

Equipamento: **bolsas** maiores (mais espaço, e a bolsa cresce no modelo), **capacetes** (os com luz deixam o farol mais forte e mais largo) e **amuletos**.

## Gemas elementais
Gemas são raras: caem em baús, no chão e nos relicários. Ficam na mochila até você **sentar numa fogueira e fundi-las na arma da mão**.

| Gema | Efeito no golpe da arma |
|---|---|
| Fogo | queima o alvo |
| Água | deixa lento e quebra mais postura |
| Eletricidade | o raio salta para o inimigo mais próximo |
| Antivida | chance de te curar a cada acerto |
| Arcano | chance de crítico com dano dobrado |

Uma gema igual à que já está na arma sobe o nível (até III). Uma gema de outro elemento ocupa um **engaste** livre: armas comuns têm 1, as mais raras chegam a 3.

## Sistemas da cratera

**Combate**
- **Bolsa viva:** com 30 almas ou mais, a bolsa abre os olhos e morde quem chega perto. Às vezes morde você.
- **Ricochete:** a bolsa arremessada quica nas paredes (até 2 vezes), e cada quique ativa um item de dentro.
- **Armas com memória:** a arma conta os abates. Aos 50, ganha um nome ("... do Goblin Catador") e +1 de dano.
- **Escudo arremessável (G):** vai e volta e interrompe quem está preparando um golpe (o broquel sempre interrompe).
- **Contra a parede:** um bicho empurrado contra a parede, um obstáculo ou uma armadilha perde muita postura.
- **Fraquezas:** cada espécie teme um elemento (+50% de dano). Depois de 3 abates, o HUD mostra o que ela teme.

**Salas**
- **Piso que desaba:** o gelo racha perto de você e cai. A cruz entre as portas nunca cai.
- **Elevador sem engrenagem:** em metade dos andares com elevador, é preciso achar a engrenagem antes.
- **Sala-espelho:** um reflexo seu sai do chão com a sua arma.
- **Câmara de eco:** cada passo que não é agachado acorda a sala.
- **Mapa rasgado:** revela as salas secretas, e as paredes falsas brilham.

**Luz**
- **Combustível do farol:** o farol gasta enquanto ilumina o breu. Recarrega na fogueira, com cristais da sala ou com o Cristal de Luz.
- **L liga e desliga o farol.** Algumas espécies fogem da luz, e outras são atraídas por ela e se perdem quando o farol apaga.
- **Vagalumes de gelo:** um enxame te segue por um tempo e ilumina em volta.
- **Sinalizador Grudento:** gruda na parede ou num bicho e brilha por 45 s.

**Eventos novos**
- **Eclipse:** todas as salas ficam no breu, e os olhos dos bichos brilham mais.
- **Tempestade magnética:** as flechas fazem curva e o metal do chão corre até você.
- **Chuva de cinzas:** apaga as fogueiras, e as salas limpas às vezes deixam bandagens.
- **Lua de sangue:** almas em dobro, mas os bichos levantam uma vez.

**Progressão**
- **Legado dos caídos:** o corpo de um explorador seu pode se levantar com a arma que ele tinha.
- **Ferreiro (acampamento):** reforja a raridade ou troca os atributos do equipamento, pagando em almas.
- **Pedra do pacto (ao lado da fogueira):** aceite uma maldição em troca de uma bênção, válida até o fim do andar.
- **Desafio do dia (menu):** a mesma seed para todos no dia, com o recorde guardado.
- **Narrador provocador:** comenta quando você morre sempre para o mesmo bicho ou entra sempre pelo mesmo lado.

**Co-op**
- **Caído:** com alguém de pé, você cai em vez de morrer. O companheiro te carrega (E) até uma fogueira, e você volta com tudo. R desiste.
- **Baú do grupo (acampamento):** o que um guarda, qualquer um pega.
- **Tocha do grupo (T):** quem carrega ilumina muito e bate 30% mais fraco; os outros ficam com o farol fraco e batem 15% mais forte.
- **Votação de porta:** a porta abre quando todos de pé entram nela; a mais votada vence. Depois de 8 s, metade dos votos basta.

## Escudos

Os escudos vão na mão livre, num slot próprio do equipamento. Eles servem com arma de uma mão ou com a bolsa. Com arco, besta ou arma de duas mãos, o escudo fica nas costas e não faz nada.

- **Broquel**: aparar fica bem mais fácil (a janela de aparo é maior).
- **Escudo redondo**: o meio-termo, com bloqueio bom e um pouco de defesa.
- **Pavês**: bloqueia muito, segura até golpes de perigo pela metade e pesa um pouco no passo.

Com escudo, a guarda cobre um arco maior à frente e gasta menos postura.

## Co-op em rede local (LAN)

De 2 a 4 exploradores na mesma rede. No menu, abra **Co-op em rede (LAN)** e digite seu nome e a arma inicial.

- **Quem hospeda** clica em *Hospedar*. O painel mostra o IP e a porta (24680). Quando todos tiverem entrado, clique em *Começar*; a semente é opcional.
- **Quem entra** digita o IP do anfitrião e clica em *Entrar*.

O anfitrião controla os inimigos, as salas, a descida e os eventos. Cada um defende e apara do próprio lado, e o loot é individual. Os inimigos ganham vida conforme o número de jogadores e miram o explorador vivo mais próximo. Quem cai volta na mesma sala. No co-op, o jogo não pausa. Se a conexão falhar, libere a porta UDP 24680 no firewall.

## Itens
Os itens são gerados combinando mais de 25 bases, 13 materiais, 12 prefixos, 12 sufixos e 5 raridades ([`itens.gd`](scripts/jogo/itens.gd)). Isso dá milhares de itens com nome próprio, como *Machado de Obsidiana Faminto do Explorador*. Há ainda 13 lendários únicos com poderes próprios, por exemplo o *Capacete do Vigia Selado*, que revela o mapa, e o *Medalhão da Segunda Chance*.

Raridades: **Comum**, **Incomum**, **Raro**, **Épico** e **Lendário**. Épicos e lendários marcam o chão com um feixe de luz. Nenhum item passa de 950 moedas.

![Arsenal](capturas/arsenal.png)

## Moedas e mercador
Inimigos e baús soltam poucas moedas, e um ímã as puxa quando você chega perto. O mercador do acampamento vende essências e equipamento gerados pela seed. Na aba de venda (Tab) ele compra o que está na sua bolsa por 35% do valor. Quando você morre, as moedas ficam no corpo junto com os itens.

## Narrador local (LLM)
Se o [Ollama](https://ollama.com) estiver rodando com o `qwen2.5:3b`, um narrador local escreve o **nome de cada andar** e o **título, a descrição e um sussurro** de cada sala. O sussurro aparece quando a sala fica vazia. A LLM só escreve texto, num JSON com formato fixo. Mapa, inimigos e itens continuam vindo do gerador por seed. A geração também usa a seed (mesma seed, mesmo texto) e fica em cache em `user://narrador_cache.json`. Sem Ollama, o jogo usa os textos prontos.

```bash
ollama serve &
ollama pull qwen2.5:3b
```

Código em [`scripts/llm/narrador.gd`](scripts/llm/narrador.gd).

## Vitrines
No menu: **Bestiário** (criaturas e animações), **Arsenal** (itens sorteados; N troca a seed, ↑↓ muda o andar) e **Vitrine** (diorama dos modelos). Esc volta ao menu.

Testes automáticos: `-- --auto=1` liga um bot que explora, luta, pega itens e desce. `-- --captura=x.png` salva uma imagem.

Outros argumentos úteis (depois de `--`): `--seed=N`, `--andar=N`, `--sala=ID`, `--bioma=floresta`, `--escuro=1` (força breu nas salas comuns), `--evento=chuva` (começa logo com o evento: nevasca, chuva, tremor, nevoa, brasas, aurora ou almas), `--acao=inventario` ou `--acao=fogueira`.

```bash
godot --path . res://scenes/mundo/exploracao.tscn -- --evento=chuva --escuro=1
```

## Bestiário
![Bestiário](capturas/bestiario.gif)

```bash
godot --path . res://scenes/vitrine/bestiario.tscn
```
Teclas: **1** parado · **2** andar · **3** atacar · **4** magia · **5** dano · **6** morrer · **7** reviver · **Espaço** liga/desliga o ciclo automático · **Tab** foca uma criatura.

| Grupo | Criaturas |
| --- | --- |
| Goblins | Goblin Catador, Goblin Xamã |
| Magos | Mago de Gelo, Acólito do Meteoro |
| Golens | Golem de Meteorito, Golem de Gelo, Sentinela Selada |
| Aranhas | Aranha de Cristal, Rastejador de Gelo |
| Entidades | Eco Perdido, Olho do Abismo, Explorador Caído |
| Camadas 1-2 | as 20 criaturas e os 5 chefes dos biomas novos (ver a tabela de biomas) |
| Personagens | Explorador, Mercador |

Close de criaturas sem abrir o jogo: `godot --path . --script tools/vitrine_criaturas.gd -- --nomes=cao_geada,mae_palida --saida=x.png`.

## Animação
As criaturas são montadas em **partes articuladas** (tronco, cabeça, braços, pernas, patas, tentáculos, cauda, cajado...) e animadas **por código** pelo [`RigVoxel`](scripts/voxel/rig_voxel.gd):

- **Estados:** parado, andar, atacar, magia, dano e morrer
- **Locomoção:** bípede, aranha (marcha alternada) e flutuante (levita, tentáculos e órbitas)
- **Morte:** a criatura se despedaça em voxels, de quatro jeitos:
  - **Desmontar:** os membros voam e viram uma chuva de voxels
  - **Explodir:** incha e estoura
  - **Desmoronar:** desaba em blocos, com poeira
  - **Desintegrar:** os voxels sobem brilhando e somem

```gdscript
var goblin := ModelosVoxel.rig("goblin_xama")
add_child(goblin)
goblin.tocar(RigVoxel.Estado.MAGIA)
```

## Modelos
Todos os modelos são gerados por código em [`scripts/voxel/modelos.gd`](scripts/voxel/modelos.gd) e [`criaturas.gd`](scripts/voxel/criaturas.gd), usando o [`VoxelBuilder`](scripts/voxel/voxel_builder.gd).

- **Criaturas:** [`criaturas.gd`](scripts/voxel/criaturas.gd) e [`criaturas_camadas.gd`](scripts/voxel/criaturas_camadas.gd), com cerca de 40 criaturas e chefes montados por partes
- **Decoração dos biomas:** [`decor_biomas.gd`](scripts/voxel/decor_biomas.gd) (cogumelos gigantes, raízes, trilhos, canos, consoles...)
- **Clima na tela:** [`assets/shaders/clima_tela.gdshader`](assets/shaders/clima_tela.gdshader) (geada, chuva, névoa, brasas, aurora, almas)
- **Dungeon:** piso, parede, pilar, porta selada, baú, caixote, fogueira, tocha, cristais de gelo, moedas
- **Água:** shader próprio ([`assets/shaders/agua.gdshader`](assets/shaders/agua.gdshader)) com refração, espuma e profundidade

O design do jogo está em [`design/README.md`](design/README.md).
