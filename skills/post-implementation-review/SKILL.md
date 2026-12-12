---
name: post-implementation-review
description: "**Revisão pós-implementação**: revisa o código que um agente (Claude Code ou equivalente) escreveu depois de implementar uma spec, um refactor ou um trabalho ad hoc. Identifica bugs, regressões, casos limite esquecidos, violações arquiteturais e implementações incompletas e, quando há problemas, gera uma spec de correção que pode voltar ao fluxo de trabalho. Gatilhos: revisão pós-implementação, revisar código, revisar implementação, revisar mudanças, o que o agente fez, o que o agente quebrou, revisão de QA, encontrar problemas, verificar implementação."
---

# Revisão pós-implementação

> **Objetivo**: depois que um agente implementa algo, esta skill faz uma revisão profunda do código que de fato mudou, identifica problemas e, quando há achados, gera uma spec de correção que volta ao fluxo de trabalho.

> **Idioma da saída**: pt-BR em toda a revisão, achados, spec de correção, mensagens e resumo. Não traduzir comandos de shell, nomes próprios técnicos, caminhos, identificadores de código nem valores literais.

---

## Contexto do projeto

Esta skill não traz contexto de produto fixo. O contexto vem sempre do repositório que está sendo revisado:

1. **`AGENTS.md`** (na raiz): stack, regras de domínio, comandos de validação (seção `## Comandos de validação`) e fluxo de specs.
2. **`CLAUDE.md`** e demais arquivos de convenção do repositório.
3. **`docs/specs/`**: a spec implementada, se houver, e o `docs/specs/EXECUCAO.md` com o registro de verificação de cada bloco.

Se o `AGENTS.md` definir padrões de arquitetura ou de código, eles são o critério da revisão. Na ausência deles, use os padrões gerais abaixo como referência:

- Todo bloco `try/catch` (ou equivalente) registra o erro com contexto; falha não é silenciada.
- Chamadas externas (banco, serviços, HTTP) têm timeout.
- Falhas transitórias têm retry com backoff, quando fizer sentido.
- Operações repetíveis são idempotentes sempre que possível.
- Falha parcial não destrói tudo (degradação graciosa).
- Funções pequenas, com responsabilidade única.
- Sem valores fixos no código que deveriam ser configuração.

Se a revisão precisar de verificação objetiva, rode os comandos das chaves da seção `## Comandos de validação` do `AGENTS.md`, nesta ordem: `format:check`, `lint`, `typecheck`, `test`, `test:integration`, `e2e` e `validate`. Pule as chaves `n/a` e `pendente`. Não invente comandos.

---

## Entrada

A skill precisa saber O QUE revisar. O usuário informa uma das opções:

1. **Descrição do que foi implementado**: "o agente acabou de implementar X no módulo Y".
2. **Diff ou branch do git**: "revise a branch `feature/foo`".
3. **Lista de arquivos alterados**: "revise as mudanças em `a.ext` e `b.ext`".
4. **Spec ou plano**: a spec original que foi implementada, para verificar a completude.
5. **Nada específico**: a revisão confere `git log` e `git diff` das mudanças recentes.

---

## Modo headless

Ativado quando os argumentos contêm a palavra `headless`. Sem ela, nada desta seção vale e o fluxo interativo segue intacto. O contrato completo está em `<diretório base da skill>/../../docs/headless.md`; leia-o antes de começar. Em resumo, as regras 1 a 6:

1. Nunca perguntar: todo ponto que pergunta vira código de erro ou segue regra documentada.
2. Ao iniciar, apagar o arquivo de `saida` (padrão `.lodge/result.json`).
3. Sempre terminar escrevendo o JSON, inclusive em erro: escrever num temporário no mesmo diretório e renomear com `mv`.
4. Proibido empurrar branch, usar o cliente de PR, fazer merge, trocar de branch, `--no-verify`, `--amend` e `reset`.
5. Commitar só o que a skill criou, com `git add <caminhos>` explícito, nunca `-A`. O `saida` e o diretório dele nunca são commitados.
6. Árvore suja no início (`git status --porcelain` com qualquer entrada fora do diretório de `saida`) → `dirty_worktree`, sem fazer nada.

Argumentos comuns (`saida`, `rodada`, `max_rodadas`, `modelo`) estão no contrato. Argumentos próprios desta skill:

- `base=<ref>` (obrigatório): branch ou commit contra o qual o diff é calculado.
- `spec=<caminho>` (opcional): spec implementada, usada para conferir completude.

### Fluxo headless

1. **Preparar**: apagar o `saida` antigo e validar os argumentos.
   - `base` ausente, ou `rodada`/`max_rodadas` inválidos (inclui `rodada > max_rodadas`) → `invalid_arguments`.
   - `git rev-parse --verify <base>` falha → `base_not_found`.
   - `spec` informada e inexistente → `spec_not_found`.
   - Árvore suja → `dirty_worktree`.
2. **Escopo**: `<base>...HEAD`. Monte o manifesto de mudanças da etapa 1 sem perguntas.
3. **Contexto de rodadas**: liste as specs de correção já commitadas na branch com `git log <base>..HEAD --diff-filter=A --name-only --format= -- 'docs/specs/*-fix-*.md'`.
4. **Revisão**: chame `subagent_type: "lodge:spec-reviewer-heavy"` com `alvo=pr`, `base`, `spec`, as convenções do repositório e as specs de correção anteriores. Com `modelo=sonnet`, passe a sobrescrita `model: "sonnet"`. Se a chamada em Opus falhar (erro do tool, cota ou indisponibilidade) ou voltar sem a linha `FIM`, repita **uma vez** com `model: "sonnet"` e marque `model_fallback: true`. Se a segunda também falhar → `reviewer_unavailable`. Converta cada linha de achado em um item de `findings` (`critical` e `high` são `blocking: true`; `medium` e `low`, `false`).
5. **Sem espera**: a etapa 4 imprime os achados no chat e segue direto.
6. **Decidir**:
   - Nenhum achado bloqueante → `approved`. Achados médios e baixos ficam em `findings`, sem spec de correção.
   - Com bloqueantes e `rodada < max_rodadas` → etapa 5 automática, **só com os achados bloqueantes**. A spec de correção ganha, no cabeçalho, `**Origem**: revisão headless, rodada <N> de <M>` e, se houver, `**Spec original**: <spec>`. `<NN>` é o próximo número livre em `docs/specs/`, contando os arquivos da árvore de trabalho. Commit: `git add <spec de correção> && git commit -m "docs(specs): add fix spec for <slug>"`. Falha → `commit_failed`. Resultado: `changes_requested` com `fix_spec_path`.
   - Com bloqueantes e `rodada == max_rodadas` → `changes_requested` com `round_limit_reached: true`, sem spec de correção.
7. **Resultado**: escreva o JSON com `kind: "pr_review"` e `head` = `git rev-parse HEAD` depois do eventual commit. Qualquer falha não prevista termina com `internal`.

Sem `spec`, a intenção da implementação vem das mensagens de commit de `<base>..HEAD`, e isso fica registrado no `summary`. A etapa 6 (tickets) nunca roda no modo headless.

---

## Fluxo de trabalho

### Etapa 1: identificar o que mudou (ÁRVORE DE TRABALHO PRIMEIRO)

> **CRÍTICO — PREVENÇÃO DE FALSOS POSITIVOS**: a maior fonte de falsos positivos é reportar problemas que já foram corrigidos na árvore de trabalho ou em commits recentes. ANTES de analisar qualquer coisa, estabeleça a verdade completa do estado atual do código. Sempre leia o conteúdo REAL de cada arquivo do disco, nunca julgue o estado atual só por diffs antigos ou pelo histórico de commits.

#### Passo 1.0 — estabelecer a verdade de base (OBRIGATÓRIO E PRIMEIRO)

Rode estes comandos ANTES de qualquer análise, independentemente do que o usuário informou:

```bash
# 1. Estado da árvore de trabalho: mudanças não commitadas são o estado mais recente
git status

# 2. Todos os commits recentes (últimos 20), para entender a linha do tempo
git log --oneline -20

# 3. Mudanças da árvore de trabalho contra HEAD (staged e unstaged): é a realidade atual
git diff HEAD

# 4. Mudanças staged especificamente
git diff --cached
```

**A árvore de trabalho e as mudanças staged representam o estado REAL atual do código.** Se um arquivo tem mudanças não commitadas, essas mudanças SÃO o código agora. NÃO reporte problemas com base em commits antigos se a árvore de trabalho já contém a correção.

#### Passo 1.1 — definir o escopo da revisão

**Se o usuário deu uma descrição ou um plano:**

1. Identifique todos os arquivos que DEVERIAM ter sido tocados segundo a descrição.
2. Localize esses arquivos no repositório.
3. **Leia o conteúdo ATUAL de cada arquivo do disco** (não do histórico do git: use `cat` ou a ferramenta de leitura no caminho real).
4. Cruze: o que deveria mudar contra o que realmente mudou.

**Se o usuário deu uma branch:**

1. `git diff <base>...{branch}` para ver todas as mudanças (`<base>` é a branch base informada; sem ela, use a branch padrão do remoto).
2. `git log <base>...{branch} --oneline` para o histórico de commits.
3. **Confira também `git status` e `git diff HEAD`**: pode haver trabalho não commitado sobre a branch.

**Se o usuário deu uma lista de arquivos:**

1. **Leia cada arquivo inteiro DO DISCO** (versão da árvore de trabalho, não um `git show` de commit antigo).
2. Confira `git log -5 {arquivo}` para mudanças recentes em cada um.

**Se não deu nada específico:**

1. `git log --oneline -20` para os commits recentes.
2. **`git status` e `git diff HEAD`** para o estado da árvore de trabalho.
3. Identifique o escopo pelas mensagens de commit E pelas mudanças da árvore de trabalho.
4. **Inclua as mudanças não commitadas no escopo: é o trabalho mais recente.**

Monte um **Manifesto de mudanças**:

```text
## Manifesto de mudanças
| Arquivo | Tipo | Linhas alteradas | Resumo |
|---|---|---|---|
| src/agentes/foo.ext | Modificado | +45 -12 | Adicionado passo prévio de preparação |
| src/servicos/bar.ext | Novo | +180 | Novo serviço |
| ... |
```

### Etapa 2: revisão profunda do código

> **REGRA ANTI-FALSO-POSITIVO**: para CADA problema que você for reportar, DEVE antes verificar que ele existe na versão ATUAL do arquivo na árvore de trabalho. Leia o arquivo real do disco antes de reportar. Se você está olhando um diff de commit antigo mas a árvore de trabalho ou um commit mais novo já corrige o problema, NÃO reporte. O estado atual no disco é a fonte de verdade, não o diff histórico.

Para CADA arquivo alterado ou novo, rode estas verificações:

#### 2.0 — ler o arquivo atual do disco (PRIMEIRO PASSO OBRIGATÓRIO)

- **Antes de qualquer análise**, leia o arquivo COMPLETO da versão atual do disco (árvore de trabalho).
- Esta é a verdade de base: todas as verificações seguintes são contra ESTA versão.
- Se `git status` mostra mudanças não commitadas no arquivo, elas são o código mais recente.
- NÃO analise uma versão antiga e depois "encontre problemas" que já estão corrigidos na árvore de trabalho.

#### 2.1 — correção

- Leia o arquivo INTEIRO (não só o diff: o contexto importa).
- O código novo faz o que a descrição ou a spec pede?
- Há erros de lógica? Off-by-one? Falta checagem de nulo?
- Todos os caminhos de execução estão cobertos? O que acontece no caminho de falha?
- Trata entradas vazias, dados ausentes e entradas malformadas?

#### 2.2 — integração

- O código novo se integra bem com o código existente?
- Os imports estão corretos? As funções e classes referenciadas existem?
- Se chama outros serviços, as interfaces batem?
- Introduz dependências circulares?
- Quebra chamadores existentes? (Busque os usos das funções alteradas.)

#### 2.3 — conformidade com padrões

- **Tratamento de erro**: todo bloco de captura de erro registra o problema com contexto estruturado?
- **Tipagem**: a linguagem é usada com as garantias de tipo que o projeto exige (conforme `AGENTS.md`)? Sem contornos de tipo sem verificação?
- **Timeouts**: chamadas externas (banco, LLM, HTTP) têm timeout?
- **Retry**: falhas transitórias têm retry com backoff?
- **Idempotência**: operações que podem ser repetidas são seguras para repetir?
- **Degradação graciosa**: falha parcial não destrói tudo?
- **Logs**: são estruturados e têm contexto suficiente para depurar em produção?
- **Tamanho das funções**: funções pequenas, com responsabilidade única?

#### 2.4 — conformidade arquitetural

- Segue os padrões existentes do repositório (conforme o `AGENTS.md` e os arquivos de convenção)?
- Está no diretório ou módulo certo?
- Respeita as fronteiras entre módulos e camadas?
- Há valores fixos que deveriam ser configuração ou variável de ambiente?
- Introduz dependências novas? Elas se justificam?

#### 2.5 — completude

- Se havia spec ou plano: confira CADA critério de aceite.
- Há TODOs ou código de placeholder deixados para trás?
- Há blocos comentados que deveriam ser removidos?
- Todo arquivo que precisava mudar foi mudado?
- Há arquivos relacionados que DEVERIAM ter sido atualizados e não foram? (Ex.: testes, tipos, exports, registro de execução em `docs/specs/EXECUCAO.md`.)

#### 2.6 — risco de regressão

- A mudança pode quebrar funcionalidade existente?
- Modifica estado compartilhado ou singletons?
- Altera assinaturas de funções de que outro código depende?
- Afeta o caminho quente (os fluxos críticos do produto)?
- Rode `grep -r` pelos usos de qualquer assinatura modificada.

### Etapa 3: classificar os problemas

> **REGRA DE ALTO SINAL (A MAIS IMPORTANTE)**: a revisão NÃO gera achados para justificar a própria existência. Se a implementação é sólida, a saída correta é uma revisão limpa, sem achados. Nunca invente ou infle problemas. Cada problema reportado precisa passar pela barra: *"Se isto não for corrigido, algo real e concreto vai quebrar, degradar ou dar problema sério daqui a pouco."*

Para cada problema encontrado, classifique:

| Severidade | Critério | Barra para reportar |
|---|---|---|
| **CRÍTICA** | Causa erro em tempo de execução, perda de dados, falha de segurança ou quebra o caminho quente. | Sempre reporte. Confiança alta exigida: precisa ser um modo de falha concreto, não especulação. |
| **ALTA** | Causa bug visível ao usuário, falha silenciosa, problema sério no futuro (risco de regressão, integração quebrada, uso ilimitado de recursos, falta de tratamento de erro num caminho de falha real, decisões arquiteturais muito caras de reverter depois). | Sempre reporte. Precisa ser uma falha concreta e plausível, não teórica. |
| **MÉDIA** | Reporte SOMENTE se for **cirúrgica E de alto valor**: mudança pequena e localizada (tipicamente <1 arquivo ou <30 min de trabalho) que reduz de forma relevante o risco ou a dívida técnica numa área quente ou crítica. | NÃO reporte nits genéricos de qualidade. Pule, a menos que a correção seja pequena e claramente valha a atenção de um dev. |
| **BAIXA** | Reporte SOMENTE se for **cirúrgica E de alto valor** E realmente valer interromper o dia de alguém. | Padrão: NÃO reporte. Estilo, nomes, docstrings faltando, ordem de imports, "poderia ser mais limpo" → pule. |

**Não-objetivos explícitos — NÃO reporte:**

- "Esta função poderia ser quebrada em funções menores" (a menos que esteja causando bugs de fato).
- "Poderia ter mais logs" (a menos que um cenário real de depuração esteja bloqueado).
- "Faltam docstrings ou tipos em helpers internos".
- "Os nomes poderiam ser mais claros".
- Preocupações especulativas do tipo "e se isto falhar um dia" sem um modo de falha concreto.
- Questões de estilo, convenção ou ordem de imports.
- Melhorias genéricas do tipo "seria bom ter".
- Grandes refatorações transversais em que o ganho é modesto.

**Evite mudanças gigantes de baixo valor.** Se a correção proposta toca muitos arquivos ou exige refatoração significativa mas o ganho é modesto, NÃO a proponha: o retrabalho e o risco de regressão não compensam. Mudanças grandes só quando o valor é claramente crítico ou alto e o estado atual comprovadamente vai causar problemas.

**Prefira precisão a cobertura.** Uma revisão curta e honesta com 2 problemas reais vale mais que uma revisão inchada com 15 nits. Na dúvida, não reporte. Se os únicos achados são médios ou baixos e não são cirúrgicos e de alto valor, devolva o veredito PASSA limpo.

### Etapa 4: apresentar os achados

```text
## Revisão pós-implementação: {Nome da implementação}

### Resumo
- Arquivos revisados: {n}
- Problemas encontrados: {críticos} críticos, {altos} altos, {médios} médios, {baixos} baixos
- Veredito geral: {PASSA / PASSA COM RESSALVAS / REPROVADA}

### Problemas CRÍTICOS
#### C1: {Título}
- **Arquivo**: `{caminho}` linha {n}
- **Problema**: {descrição}
- **Evidência**: {o trecho de código problemático}
- **Impacto**: {o que quebra em produção}
- **Correção**: {o que precisa mudar}

### Problemas ALTOS
#### A1: {Título}
...

### Problemas MÉDIOS
#### M1: {Título}
...

### Problemas BAIXOS
#### B1: {Título}
...

### O que está bom ✓
- {observações positivas: importantes para o moral e para o contexto}

### Índice de completude
- Critérios da spec atendidos: {x}/{total}
- Faltando: {lista dos critérios não atendidos}
```

**AGUARDE o usuário revisar os achados antes de gerar correções.** No modo headless, siga a seção Modo headless em vez de aguardar.

### Etapa 5: gerar a spec de correção

Se há problemas CRÍTICOS ou ALTOS (ou se o usuário quer correções também para os MÉDIOS):

1. **Agrupe os problemas relacionados** em blocos lógicos de correção:
   - Problemas no mesmo arquivo ou módulo: um bloco.
   - Problemas com a mesma causa raiz: um bloco.
   - Não faça blocos granulares demais: cada um deve ser uma unidade coerente de trabalho.

2. **Gere a spec de correção no formato do `/lodge:spec-generator`** (mesmo Mapa de dependências, blocos numerados, linha de commit no passo 0 e critérios de aceite):
   - Cada bloco tem: nome, descrição (com a evidência do problema), arquivos a tocar, critérios de aceite e instrução para o agente implementador.
   - Convenção de nome: `[CORREÇÃO] {nome_da_implementação_original}: {resumo_do_problema}`.
   - A instrução deve incluir o código ESPECÍFICO que precisa mudar e a correção ESPECÍFICA.

3. **Saída**: arquivo em `docs/specs/<NN>-fix-<slug>.md`, com o próximo número livre em `docs/specs/`.

4. **Não crie tickets por iniciativa própria.** A etapa 6 só roda se o usuário pedir explicitamente.

### Etapa 6: integração com tickets (só se o usuário pedir)

Só se o usuário pedir: (nunca no modo headless)

1. Mapeie cada bloco de correção para um item do sistema de tickets que ele indicar.
2. Os blocos recebem uma marcação que os identifica como `CORREÇÃO:{ImplementaçãoOriginal}`.
3. Agrupe-os em sequência para que o agente implementador os pegue juntos.
4. A classificação de severidade segue as regras do time.

### Etapa 7: resumo final obrigatório (com limite de palavras)

⚠️ **OBRIGATÓRIO**: ao concluir a revisão (e a spec de correção, se houver), feche a mensagem com um **Resumo final** que respeite o limite abaixo.

**Padrão fixo:**

```markdown
## Resumo

**Veredito:** PASSA | PASSA com ressalvas | REPROVADA

**Achados (uma linha cada):**
- C1 — [Título]: [o que quebra, em uma linha]
- A1 — [Título]: [o que quebra, em uma linha]
- ...

**Próximo passo:** [uma frase. Ex.: "Nenhuma ação necessária, está tudo certo." | "Gerar a spec de correção com C1, A1 e A2." | "Confirmar antes de gerar correções para M1."]
```

**Regras estritas:**

- **Limite rígido: 150 palavras no total.**
- **Uma linha por achado.** Se o "o que quebra" não cabe em uma linha, a redação está errada.
- **Não repita explicações.** Não repita evidências, impacto detalhado nem a correção proposta.
- **Se o veredito for PASSA limpo**, o resumo tem no máximo 1 ou 2 frases: "Revisão limpa. {N} arquivos revisados, sem achados críticos ou altos. {Uma observação positiva opcional}."
- **Sem emojis decorativos.**
- **Sem metacomentários** como "fiz uma análise profunda".

Se houver mais de 10 achados, agrupe por severidade: "Críticos (3): X, Y, Z atacam tal coisa; Altos (4): ..." e mantenha o limite de 150 palavras.

---

## Casos especiais

### Revisando um refactor

Quando a implementação foi um refactor (e não uma feature nova):

- Foco extra em: quebrou chamadores existentes? Todos os usos foram atualizados?
- Confirme que o refactor REALMENTE reduziu a complexidade (e não só moveu a complexidade de lugar).
- Verifique que não houve mudança de comportamento, a não ser que seja intencional.

### Revisando a implementação de uma spec

Quando há uma spec para comparar:

- Percorra critério por critério da spec.
- Para cada um: encontre o código que o atende, ou marque como faltando.
- Procure "enfeite não pedido": código que vai além da spec (pode introduzir bugs).

### Revisando trabalho ad hoc

Quando o agente fez algo a partir de uma conversa, sem spec formal:

- Pergunte ao usuário qual era a intenção. No modo headless não pergunta: sem `spec`, a intenção vem das mensagens de commit de `<base>..HEAD`, registrado no `summary`.
- Foco maior em risco de integração e de regressão.
- Atenção extra a escopo que cresceu sem combinação.

---

## Regras de segurança

1. **NUNCA gere correções sem apresentar os achados antes**: o usuário precisa ver o que foi encontrado e decidir o que corrigir. Exceção: no modo headless os achados vão para o JSON e só os bloqueantes geram correção.
2. **Seja específico com evidências**: sempre mostre o código real, o caminho do arquivo e o número da linha. "Pode haver um problema" não serve. "A linha 47 de `servico.ext` faz `catch` vazio e silencia falhas de migração" serve.
3. **Confira o seu trabalho**: antes de reportar um problema, verifique que ele é real. Leia o código ao redor: pode haver um motivo para aquele padrão.
4. **Não grite lobo à toa**: se a implementação parece sólida, diga isso. Nem toda revisão precisa achar problemas. Uma revisão limpa é informação valiosa.
5. **Respeite a intenção original**: entenda o que estava sendo feito antes de criticar como foi feito. A implementação pode ter trade-offs válidos.
6. **Agrupe as correções com critério**: não crie 20 blocos minúsculos de correção. Agrupe problemas relacionados em blocos coerentes que um dev consiga implementar de uma vez.
7. **A spec de correção precisa ser autocontida**: um agente que lê a spec deve entender o problema E a solução, sem reler o relatório da revisão.
8. **VERIFIQUE CONTRA A ÁRVORE DE TRABALHO ANTES DE REPORTAR (CRÍTICO)**: esta é a regra mais importante. Antes de reportar QUALQUER problema, confirme que ele existe no arquivo ATUAL do disco. Rode `grep -n "{padrão problemático}"` no arquivo ou leia-o diretamente. Se a árvore de trabalho ou um commit recente já corrige o problema, NÃO reporte. Reportar problemas já corrigidos destrói a confiança na revisão. Na dúvida, releia o arquivo do disco.
9. **Prefira o estado atual a diffs históricos**: se `git diff HEAD~5` mostra um problema mas o arquivo atual no disco não o tem, o problema está CORRIGIDO. Não reporte. A árvore de trabalho sempre vence a análise histórica.
10. **Reconheça correções recentes explicitamente**: se você notar que problemas de commits antigos foram resolvidos em commits novos ou na árvore de trabalho, registre isso de forma positiva em "O que está bom", em vez de ignorar.
11. **Não pule o Resumo final da etapa 7.** Se a revisão foi gerada, feche com um Resumo, respeitando o limite de 150 palavras.
