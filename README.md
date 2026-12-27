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
Na primeira vez, e depois de um `git pull` que traga assets novos, o script importa os recursos (`godot --headless --path . --import`). Sem isso o Godot não conhece as classes do projeto e o menu abre quebrado. Para forçar: `./jogar.sh --reimportar`.
Abre o menu: **Nova expedição** gera um andar aleatório, e **Expedição com seed** repete um mapa (números ou palavras viram seed).

| Comando | Ação |
|---|---|
| WASD | andar |
| Clique esquerdo | combo de bolsa: varrida de lado, revés e giro de 360° |
| Segurar o clique | carrega o golpe forte (até 3,5× o dano) |
| Clique direito | arremessa a bolsa, que explode ativando todos os itens |
| Espaço | pulo (clique no ar = mergulho com a bolsa e onda de choque) |
| Shift | deslize rápido com esquiva |
| E | pegar item · abrir baú · revirar corpo · romper o selo |
| Tab / I | bolsa e equipamento (X largar, Q pôr a arma no bolso) |
| Esc | pausa |

O personagem mira no mouse. Depois de arremessar a bolsa, ele luta no soco ou com a **arma do bolso** até pegar a bolsa de volta.

## Exploração
Cada andar é gerado por seed e mostrado **uma sala por vez**, com transição nas portas. Ele tem de 8 a 12 salas em grade, com laços, uma entrada, um acampamento com o mercador e a **câmara do selo**, onde um golem guardião protege a descida.

Tipos de sala: salão, cripta congelada, salão alagado, caverna de cristal, ponte sobre o abismo, acampamento e câmara do selo. A descrição de cada sala é um dicionário no formato JSON ([`gerador_andar.gd`](scripts/gerador/gerador_andar.gd)), para uma LLM local preencher depois.

| Salão alagado | Ponte sobre o abismo |
|---|---|
| ![Lago](capturas/sala_lago.png) | ![Ponte](capturas/sala_ponte.png) |
| **Cripta congelada** | **Câmara do selo** |
| ![Cripta](capturas/sala_cripta.png) | ![Escada](capturas/sala_escada.png) |

Ao morrer, o corpo e tudo que você carregava ficam na sala, e outro explorador desce pela corda. Dá para voltar e revirar o corpo.

## A bolsa é a arma
O explorador ataca girando o saco por cima do ombro. **Tudo que vai dentro da bolsa muda o golpe:**

- **Armas** (espada, adaga, machado, martelo, lança, foice, picareta, cajado, maça): somam dano, crítico e alcance, e aparecem saindo da bolsa.
- **Essências:** Brasa Viva (queima), Cristal de Gelo (deixa lento e, no nível III, congela), Fragmento de Meteoro (explosão em área) e Lágrima do Abismo (rouba vida). Itens iguais sobem o nível.
- **Combinações:** Choque Térmico (fogo + gelo), Erupção (fogo + meteoro), Granizo (gelo + meteoro), Chama Faminta (abismo + fogo).

Equipamento: **bolsas** maiores (mais espaço, e a bolsa cresce no modelo), **capacetes** (o de minerador acende um farol) e **amuletos**.

## Itens
Os itens são gerados combinando 25 bases, 13 materiais, 12 prefixos, 12 sufixos e 5 raridades ([`itens.gd`](scripts/jogo/itens.gd)). Isso dá milhares de itens com nome próprio, como *Machado de Obsidiana Faminto do Explorador*. Há ainda 13 lendários únicos com poderes próprios, por exemplo o *Capacete do Vigia Selado*, que revela o mapa, e o *Medalhão da Segunda Chance*.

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

## Bestiário
![Bestiário](capturas/bestiario.gif)

```bash
godot --path . res://scenes/vitrine/bestiario.tscn
```
Teclas: **1** parado · **2** andar · **3** atacar · **4** magia · **5** dano · **6** morrer · **7** reviver · **Espaço** liga/desliga o ciclo automático · **Tab** foca uma criatura.

| Grupo | Criaturas |
|---|---|
| Goblins | Goblin Catador, Goblin Xamã |
| Magos | Mago de Gelo, Acólito do Meteoro |
| Golens | Golem de Meteorito, Golem de Gelo, Sentinela Selada |
| Aranhas | Aranha de Cristal, Rastejador de Gelo |
| Entidades | Eco Perdido, Olho do Abismo, Explorador Caído |
| Personagens | Explorador, Mercador |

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

- **Criaturas:** [`scripts/voxel/criaturas.gd`](scripts/voxel/criaturas.gd), com 14 criaturas montadas por partes
- **Dungeon:** piso, parede, pilar, porta selada, baú, caixote, fogueira, tocha, cristais de gelo, moedas
- **Água:** shader próprio ([`assets/shaders/agua.gdshader`](assets/shaders/agua.gdshader)) com refração, espuma e profundidade

O design do jogo está em [`design/README.md`](design/README.md).
