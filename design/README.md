# Beneath the Crater: esquemas de design

Esta pasta guarda os documentos de design: personagens, inimigos, andares, economia e os prompts da LLM local.
A história original está em `../../historia.md` e as imagens de referência estão em `../../`.

## Premissa
Um meteoro caiu e matou metade do planeta. O impacto alterou o núcleo da Terra, e a outra metade entrou numa era glacial.
Os sobreviventes vivem dentro da cratera. Os andares mais fundos estão selados e são monitorados.
Poucos são escolhidos para descer e descobrir o que há no fundo. Você é um deles.

## Pilares
- Dungeon com mapas e inimigos gerados por **seed**
- **Morte:** o corpo e os itens ficam no andar e você renasce com outro explorador
- **Economia escassa:** poucas moedas de ouro, nenhum item na faixa de 1000 moedas
- **Andares temáticos** (gelo, frio...), todos sombrios
- **Magia**
- **Água bonita** (shader próprio)
- **LLM local** gera personagens, trechos de mapa e eventos
- Exportação para **Windows e Linux**

## Estrutura do projeto
| Pasta | Conteúdo |
|---|---|
| `scenes/` | cenas: mundo, personagens, inimigos, ui |
| `scripts/` | gerador (seed), jogador, inimigos, economia, llm |
| `assets/modelos/` | modelos voxel: personagens, inimigos, dungeon, agua, itens, props |
| `assets/shaders/` | shaders (água, gelo, névoa) |
| `design/` | estes documentos |
