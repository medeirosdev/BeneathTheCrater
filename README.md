# BeneathTheCrater

Roguelike de dungeon em voxel feito em **Godot 4.8**.

Um meteoro caiu e matou metade do planeta. O impacto alterou o núcleo da Terra e a outra metade entrou numa era glacial.
Os sobreviventes se refugiaram dentro da própria cratera. Os andares mais fundos estão selados e são monitorados.
Poucos são escolhidos para descer e descobrir o que há no fundo. Você é um deles.

![Vitrine](capturas/vitrine_geral.png)

| Frente | Costas |
|---|---|
| ![Explorador](capturas/explorador_frente.png) | ![Explorador costas](capturas/explorador_costas.png) |

## Como abrir
```bash
godot -e --path .
```
Aperte **F5** para abrir a vitrine dos modelos.

Controles: arrastar o mouse gira · roda dá zoom · WASD move · Q/E gira · Tab foca o próximo modelo · R volta à visão geral · L mostra/esconde nomes.

Para ver um modelo sozinho:
```bash
godot --path . res://scenes/vitrine/vitrine.tscn -- --modelo=explorador
```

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
