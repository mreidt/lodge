---
name: spec-generator
description: "**Gerador de specs**: analisa o código e um conjunto de pedidos de feature e produz uma spec de implementação dividida em blocos independentes, com análise de dependências e paralelismo. Use ao planejar uma feature grande, quebrar trabalho em blocos ou gerar spec a partir de feedback ou requisitos. Gatilhos: spec, plano de implementação, quebra de feature, plano de blocos, grafo de dependências, paralelismo."
---

# Gerador de specs

Gera specs de implementação a partir da análise do código e de pedidos de feature, divididas em blocos com análise de dependências e paralelismo. Esta skill faz parte do fluxo do Lodge: a spec gerada é endurecida por `/lodge:spec-hardener`, executada por `/lodge:run-spec` e revisada por `/lodge:post-implementation-review`.

> **Idioma da saída**: pt-BR em todo o conteúdo (spec, análise, mensagens e resumo final). Não traduzir nomes de arquivo, identificadores de código, comandos, caminhos e valores literais.

## Regra obrigatória: commit atômico por bloco

Todo bloco da spec DEVE instruir o agente implementador a commitar ao concluir o bloco, antes de seguir para o próximo. Na "Solução proposta" de cada bloco, o primeiro subpasso é:

> 0\. Ao concluir este bloco, rode `git add -A && git commit -m "<tipo>(<escopo>): <assunto>"` antes de seguir para o próximo bloco.

Isso garante um commit pequeno por bloco. Se algo quebrar num bloco posterior, é possível reverter sem perder o trabalho dos blocos anteriores. A regra vale para todos os blocos, sem exceção.

### Formato da mensagem de commit (inegociável)

Os commits de bloco seguem **Conventional Commits 1.0.0**, como todos os commits do repositório. `Bloco 3: renderiza achados` NÃO é mensagem válida: o número do bloco pertence à spec, não ao histórico.

```
<tipo>(<escopo>): <assunto>
```

- **tipo**: `feat` | `fix` | `refactor` | `test` | `docs` | `chore`, escolhido pelo que o bloco realmente faz, não pelo tema geral da spec. Um bloco que só move código é `refactor`, mesmo dentro de uma spec de feature.
- **escopo**: a área que o bloco toca. Pode ser omitido em blocos transversais.
- **assunto**: modo imperativo, minúsculo, sem ponto final.

Antes de escrever as linhas de commit, consulte as convenções do repositório: `git log --format=%s -30` e o `AGENTS.md` (e o `CLAUDE.md`, se existir). Use os tipos e escopos já em uso, sem inventar novos. A convenção do repositório sempre vence os padrões acima.

Exemplos de commits de bloco bem formados:

```
fix(api): emite seções estruturadas do relatório em vez de texto corrido
feat(ui): renderiza a lista de respondidas no painel de análise
refactor(core): extrai o validador compartilhado para um módulo próprio
```

**Nunca** instrua o agente a incluir trailer `Co-Authored-By` de IA, nem nas linhas de commit da spec.

## Princípio: soluções que um time de ponta entregaria

Antes de planejar qualquer bloco, pergunte: **"Como uma equipe de engenharia séria e referência no mercado resolveria isto?"**

Não proponha remendos, contornos ou correções de curto prazo. Cada bloco deve representar a solução arquiteturalmente mais robusta, a que um time sênior escolheria se tivesse de manter o código por anos:

- **Arquitetura primeiro.** Se o problema é estrutural, a solução é estrutural. Não cubra código mal desenhado com remendos: proponha refatorar a base quando necessário.
- **Padrões consagrados.** Se existe uma forma padrão no ecossistema da stack, use-a em vez de algo ad hoc.
- **Pense em escala.** Mesmo que o sistema não tenha usuários hoje, desenhe como se fosse ter milhares. Separação de responsabilidades, contratos claros entre módulos, tratamento de erro robusto.
- **Sem atalhos.** Se a solução correta exige mais trabalho, proponha-a. Um bloco maior e bem feito vale mais que três blocos pequenos que são remendos.
- **Pesquise antes de propor.** Na dúvida sobre a melhor prática, veja como ferramentas de referência resolvem o mesmo problema.

Este princípio vale para todos os blocos. O gerador não produz specs que apenas "funcionam": produz specs que um responsável técnico respeitaria.

## O que esta skill produz

Dados um repositório e um conjunto de pedidos de feature (feedback, requisitos, ideias):

1. **Um arquivo de spec** em markdown, com blocos de implementação independentes. Cada bloco tem análise de código real, solução concreta e avaliação de risco.
2. **Uma análise de dependências**: quais blocos podem rodar em paralelo e quais precisam ser sequenciais, maximizando o trabalho paralelo.

**Comportamento padrão**: gerar o arquivo de spec e a análise de dependências. Criar tickets num sistema externo é opcional e só acontece se o usuário pedir explicitamente.

## Fluxo principal

### Etapa 1: entender o pedido

Leia os pedidos com atenção. Eles podem chegar como:

- feedback informal ("deveria fazer X, Y não funciona, quero Z");
- uma lista de features ou requisitos;
- uma feature grande que precisa ser decomposta;
- relatos de bug que implicam mudança de arquitetura.

Antes de mergulhar no código, identifique os problemas distintos. Cada problema provavelmente vira um bloco.

### Etapa 2: análise profunda do código

É a etapa mais importante. O valor da spec vem de entender o código real, não de conselhos genéricos.

**Como explorar o código:**

1. Comece pelos pontos de entrada: arquivos principais da aplicação, handlers de rota, definições de estado.
2. Para cada pedido, rastreie o caminho de código relevante: o que renderiza isto, qual estado ou módulo trata isto, quais chamadas faz, quais tipos definem os dados.
3. Leia os arquivos de verdade. Anote caminhos, números de linha, nomes de funções e de variáveis.
4. Entenda os padrões do código (gerência de estado, estrutura de módulos, padrão de chamadas).

Use as ferramentas de busca para achar arquivos e padrões e leia os arquivos em detalhe. Para buscas amplas, delegue a um subagent de exploração.

**O que procurar em cada arquivo:**

- Comportamento atual (o que existe hoje).
- O que falta (diferença entre o estado atual e a feature desejada).
- O que precisa mudar (funções, tipos e componentes específicos).
- Dependências entre arquivos (imports, tipos compartilhados, contratos de API).

### Etapa 3: rascunhar os blocos (sem ordem ainda)

Depois da análise, rascunhe todos os blocos como conjunto de trabalho interno. Nesta etapa NÃO atribua números finais: use rótulos provisórios (A, B, C). O objetivo é identificar todo o trabalho necessário sem se preocupar com a ordem.

Para cada bloco, rascunhe: Problema, Impacto hoje, Estado atual do código, Solução proposta, Arquivos afetados, Avaliação de risco e Critérios de aceite (no formato de bloco abaixo).

### Etapa 4: análise de dependências e ordenação

⚠️ **CRÍTICO**: esta etapa DEVE acontecer ANTES de escrever o arquivo final. Os blocos devem ser numerados e ordenados pelo nível de implementação.

1. **Sobreposição de arquivos**: quais blocos tocam os mesmos arquivos? Sobreposição cria risco de conflito de merge se forem implementados em paralelo.
2. **Dependências de dados**: o bloco B precisa de um tipo, API ou estado que o bloco A introduz? Isso é dependência forte.
3. **Dependências lógicas**: a solução do bloco B assume que a solução do bloco A já está em vigor? Mesmo sem sobreposição de arquivos, isso impõe ordem.

Monte o grafo de dependências e atribua níveis:

- **Nível 0**: blocos sem dependências (podem começar agora).
- **Nível 1**: blocos que dependem apenas do nível 0.
- **Nível 2 ou mais**: blocos que dependem do nível 1, e assim por diante.

Atribua os números finais na ordem de implementação:

- Blocos do nível 0 recebem os menores números (Bloco 1, 2, 3...).
- Blocos do nível 1 vêm em seguida (Bloco 4, 5...).
- Blocos de nível 2 ou mais recebem os maiores.
- Dentro do mesmo nível, ordene por prioridade (Crítica, Alta, Média, Baixa).

Assim a numeração sozinha mostra a ordem de implementação: comece no Bloco 1, siga em sequência, e as dependências são sempre respeitadas.

Inclua estimativa de esforço por bloco quando o código der contexto suficiente.

**Quando a spec tiver fases**, o mapa de dependências agrupa os níveis por fase, como no exemplo abaixo. Os níveis são numerados globalmente (o nível da Fase 2 continua a contagem da Fase 1) e os blocos seguem numeração contínua:

```
Fase 1 — Plugin com o fluxo atual (manual, sem run-spec)
  Nível 0:
  └── Bloco 1 (Esqueleto) — sem dependências
  Nível 1:
  ├── Bloco 2 (run-spec) ← depende do Bloco 1
  └── Bloco 3 (Skills) ← depende do Bloco 1

Fase 2 — Skill lodge-repo (depende da Fase 1)
  Nível 2:
  └── Bloco 4 (lodge-repo) ← depende do Bloco 2
```

No corpo da spec, com fases, use **somente** `## ── Fase N ──` antes do primeiro bloco de cada fase, seguido dos blocos `## BLOCO N:` (sem cabeçalhos `## ── Nível K ──`, que valem só quando não há fases). Sem fases, use `## ── Nível K (...) ──` como no modelo da etapa 5.

### Etapa 5: escrever a spec final (blocos ordenados por nível)

Crie um arquivo markdown em `docs/specs/<NN-slug>.md` (ou no caminho indicado pelo usuário). Os blocos DEVEM estar ordenados por nível: todos os do nível 0 primeiro, depois o nível 1, depois os demais. Os números atribuídos na etapa 4 são definitivos.

A spec abre com o Mapa de dependências, para que o leitor veja o plano de execução de imediato:

```markdown
# SPEC: [Título]

**Versão**: 1.0
**Data**: [hoje]
**Status**: Rascunho

---

## Resumo

[2 a 3 frases: o que a spec cobre, quantos blocos, qual é o estado final]

---

## Perfil de execução (opcional)

| Chave | Comando |
|---|---|
| `format:check` | n/a (<motivo>) |
| `lint` | `<comando>` |
| `typecheck` | pendente |
| `test` | `<comando>` |
| `test:integration` | n/a (<motivo>) |
| `e2e` | n/a (<motivo>) |
| `validate` | `<comando>` |

---

## Mapa de dependências

Nível 0 (começa agora, em paralelo):
├── Bloco 1 (Nome) — sem dependências
└── Bloco 2 (Nome) — sem dependências

Nível 1 (depois do nível 0):
├── Bloco 3 (Nome) ← depende do Bloco 1
└── Bloco 4 (Nome) ← depende do Bloco 2

Nível 2 (depois do nível 1):
└── Bloco 5 (Nome) ← depende dos Blocos 3 e 4

> Os blocos abaixo seguem este mapa. Número do bloco = ordem de implementação.

---

## ── Nível 0 (começa agora, em paralelo) ──

## BLOCO 1: [Nome descritivo]

### Problema

> [Citação ou paráfrase do pedido original]

[1 a 2 parágrafos explicando o problema no contexto. O que acontece hoje? Por que não basta?]

### Impacto hoje

**O que acontece AGORA porque isto não está resolvido/construído:**

- **Impacto no usuário**: [o que o usuário final vivencia?]
- **Impacto no negócio**: [prejudica a credibilidade? trava outras features? gera dívida técnica crescente?]
- **Severidade**: Crítica | Alta | Média | Baixa

> **Resumo**: [uma frase honesta sobre o impacto]

### Estado atual do código

**`caminho/do/arquivo.ext`**: [o que este arquivo faz hoje em relação ao bloco. Cite funções, tipos e números de linha específicos.]

### Solução proposta

Subpassos numerados (1.1, 1.2 etc.). O subpasso 0 é sempre o commit do bloco. Cada subpasso:
- nomeia o arquivo que será alterado ou criado;
- mostra as estruturas de dados envolvidas;
- explica a lógica: não só "o quê", mas "por quê";
- inclui mockups em ASCII para mudanças de interface.

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `caminho/do/arquivo.ext` | [descrição curta da mudança] |
| `caminho/do/novo-arquivo.ext` | **NOVO** — [finalidade] |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| [o que pode quebrar] | Baixo / Médio / Alto | [como mitigar] |

**Risco total do bloco**: Baixo | Médio | Alto

### Critérios de aceite

- [ ] [critério concreto e testável]
- [ ] [outro]
- [ ] [tratamento de caso limite]

---

## BLOCO 2: [Próximo bloco do nível 0]
...

---

## ── Nível 1 (depois do nível 0) ──

## BLOCO 3: [Primeiro bloco do nível 1]
...
```

**Seção `## Perfil de execução` (opcional).** Inclua-a quando a spec precisar de comandos próprios. Ela usa as sete chaves do contrato (`format:check`, `lint`, `typecheck`, `test`, `test:integration`, `e2e`, `validate`), e a interface é o código de saída (0 passa). Cada célula traz um comando, `n/a (<motivo>)` (pula a chave; o motivo é obrigatório) ou `pendente` (o comando ainda não existe). Quando a spec e o `AGENTS.md` definem a mesma chave, **a spec vence**. Sem a seção, o `run-spec` usa o `AGENTS.md`. Não invente comando para uma chave que não se sabe preencher.

**Princípios-chave da spec:**

- **Blocos ordenados por nível.** Nível 0 primeiro, depois nível 1, depois os demais. Os números refletem essa ordem.
- **Seja específico no código.** Cite funções, tipos, caminhos e números de linha reais. Quem implementa precisa saber exatamente onde olhar.
- **Mostre as estruturas de dados.** Quando um bloco envolve estado novo, resposta de API nova ou tipos novos, mostre as interfaces explicitamente.
- **Inclua mockups visuais.** Em mudanças de interface, mockups em ASCII comunicam o layout melhor que parágrafos.
- **Cada bloco é autocontido.** Alguém deve conseguir ler um único bloco e implementá-lo, mesmo que dependa de outro já concluído.
- **Sem preocupação com compatibilidade retroativa, salvo quando ela se aplicar.** Se o sistema é novo, não adicione lógica de migração nem feature flags para comportamento antigo.
- **Avalie o risco com honestidade.** Indicadores de risco alto: toca caminhos críticos (autenticação, cobrança, deploy), altera estado ou tipos compartilhados por muitos arquivos, tem concorrência ou async complexo, integra API externa, faz migração de dados. Médio: toca 5 ou mais arquivos, altera slice de estado ou contrato de API. Baixo: mudança isolada, apenas aditiva.
- **Impacto é obrigatório.** Todo bloco DEVE ter a seção "Impacto hoje". Sem ela, quem decide não consegue priorizar.

### Etapa 6: criar tickets (SOMENTE SE O USUÁRIO PEDIR)

**Não faça esta etapa por padrão.** Crie tickets apenas quando o usuário pedir explicitamente. Se pedir, mapeie cada bloco para um item do sistema de tickets que o usuário indicar, usando as propriedades que ele definir. Esta skill não assume nenhum sistema específico.

### Etapa 7: apresentar o resultado

1. Salve o arquivo de spec no caminho combinado (por padrão, `docs/specs/`).
2. Apresente a análise de dependências e paralelismo no chat.
3. Se os tickets não foram criados, lembre que estão disponíveis caso o usuário queira.
4. Se foram criados, confirme com os links.
5. Ofereça aprofundar um bloco específico.

### Etapa 8: resumo final obrigatório (com limite de palavras)

⚠️ **OBRIGATÓRIO**: ao concluir a spec, feche a mensagem com um **Resumo final** que respeite o limite abaixo.

**Padrão fixo:**

```markdown
## Resumo

**Blocos (uma linha cada):**
- Bloco 1 — [Nome]: [o que faz, em uma linha]
- Bloco 2 — [Nome]: [o que faz, em uma linha]
- ...

**Ordem de execução:** [no máximo 2 a 3 frases. Quais blocos começam em paralelo, o que vem depois, qual é o caminho crítico.]
```

**Regras estritas:**

- **Limite rígido: 150 palavras no total.**
- **Uma linha por bloco.** Se "o que faz" não cabe em uma linha, a descrição está errada.
- **Não repita explicações.** Não repita o porquê, o impacto nem os arquivos.
- **Sem emojis decorativos** (marcadores de severidade são aceitos).
- **Sem metacomentários** como "espero que ajude".

## O que NÃO fazer

- Não escreva specs genéricas que serviriam para qualquer código. Cada linha deve referenciar código real.
- Não proponha blocos pequenos demais (uma mudança de 10 linhas) nem grandes demais (reescrita completa). Cada bloco deve ser algo de 1 a 4 dias de trabalho.
- Não pule a análise do código. Uma spec sem referências de código é só uma lista de desejos.
- Não crie tickets sem pedido explícito do usuário.
- Não pule a seção "Impacto hoje": sem impacto, a spec não serve para priorizar.
- Não pule o Resumo final da etapa 8. Respeite o limite de 150 palavras.
- Não escreva mensagens de commit de bloco como `Bloco N: ...`. Devem ser Conventional Commits, e nunca carregar trailer `Co-Authored-By: Claude`.
