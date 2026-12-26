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

## Modelos
Todos os modelos são gerados por código em [`scripts/voxel/modelos.gd`](scripts/voxel/modelos.gd), usando o [`VoxelBuilder`](scripts/voxel/voxel_builder.gd).

- **Personagens:** explorador, mercador
- **Inimigos:** rastejador de gelo, golem de meteorito
- **Dungeon:** piso, parede, pilar, porta selada, baú, caixote, fogueira, tocha, cristais de gelo, moedas
- **Água:** shader próprio ([`assets/shaders/agua.gdshader`](assets/shaders/agua.gdshader)) com refração, espuma e profundidade

O design do jogo está em [`design/README.md`](design/README.md).
