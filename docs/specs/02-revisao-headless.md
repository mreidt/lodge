# SPEC: Revisão headless de spec e de PR

**Versão**: 1.0
**Data**: 2026-12-12
**Status**: Rascunho

---

## Resumo

Permite que um chamador externo (um orquestrador que roda `claude -p` sem humano na conversa) revise a spec (`spec-hardener`) e o PR (`post-implementation-review`) de forma automática. Com achados bloqueantes no PR, a revisão gera a spec de correção e a commita na branch do PR. Implementar essa correção é responsabilidade do chamador.

As duas skills ganham um modo `headless` que nunca pergunta, sempre termina e escreve um JSON de resultado num caminho combinado. A revisão final roda num novo agent `spec-reviewer-heavy` (Opus, com fallback para Sonnet). A revisão por bloco do `run-spec` continua no Sonnet. São 5 blocos em 3 níveis. O lodge não faz push, não posta no GitHub e não faz merge.

---

## Mapa de dependências

Nível 0 (começa agora, em paralelo):
├── Bloco 1 (Contrato headless e schema do resultado) — sem dependências
└── Bloco 2 (Agent spec-reviewer-heavy em Opus) — sem dependências

Nível 1 (depois do nível 0):
├── Bloco 3 (Modo headless no post-implementation-review) ← depende dos Blocos 1 e 2
└── Bloco 4 (Modo headless no spec-hardener) ← depende dos Blocos 1 e 2

Nível 2 (depois do nível 1):
└── Bloco 5 (Documentação, verificação estrutural e versão 1.1.0) ← depende dos Blocos 3 e 4

> Os blocos abaixo seguem este mapa. Número do bloco = ordem de implementação.

Os Blocos 3 e 4 tocam arquivos diferentes e podem rodar em paralelo.

---

## ── Nível 0 (começa agora, em paralelo) ──

## BLOCO 1: Contrato headless e schema do resultado

### Problema

As skills de revisão do lodge só produzem texto livre no chat e, nos pontos de ambiguidade, perguntam ao usuário. Um chamador que roda `claude -p` não tem a quem responder nem como extrair o veredito sem interpretar markdown. Antes de mudar as skills, é preciso um contrato único, que as duas skills e qualquer chamador sigam: argumentos, regras de comportamento, formato do JSON, códigos de erro e regra de rodadas.

### Impacto hoje

- **Impacto no usuário**: não dá para automatizar revisão nem correção; tudo depende de alguém no chat.
- **Impacto no negócio**: trava a integração com orquestradores que usam a conta do Claude. A alternativa é pagar a API para revisar.
- **Severidade**: Alta

> **Resumo**: sem contrato, cada skill inventaria a própria saída e o chamador teria de interpretar texto.

### Estado atual do código

**`skills/post-implementation-review/SKILL.md`**: a seção "Entrada" (linha 36) aceita cinco formas em linguagem natural. A linha 242 diz "**AGUARDE o usuário revisar os achados antes de gerar correções.**" Não há saída em arquivo.

**`skills/spec-hardener/SKILL.md`**: a etapa 1 (linha 26) diz "Se não estiver claro, liste os arquivos em `docs/specs/` e pergunte." A etapa 5 (linha 229) só imprime o resumo no chat.

**`agents/spec-reviewer.md`**: tem uma saída rígida em texto (`VEREDITO`, `VERIFICAÇÃO`, `ACHADOS`). É o precedente de saída estruturada do plugin.

O plugin não tem `docs/` de referência fora de `docs/specs/`, nem `schemas/`. As skills recebem do Claude Code a linha "Base directory for this skill: <caminho>" quando carregam. É por ela que uma skill acha arquivos do plugin; não há variável de ambiente garantida.

### Solução proposta

0\. Ao concluir este bloco, rode `git add -A && git commit -m "feat(headless): define headless contract and result schema"` antes de seguir para o próximo bloco.

1.1. **`docs/headless.md`** (NOVO): referência do contrato. As skills apontam para ele com o caminho `<diretório base da skill>/../../docs/headless.md`. Conteúdo:

- **Ativação**: o modo liga quando os argumentos da skill contêm a palavra `headless`. Sem ela, o comportamento interativo atual fica intacto.
- **Argumentos comuns** (`chave=valor`, separados por espaço):

  | Argumento | Padrão | Uso |
  |---|---|---|
  | `headless` | — | liga o modo |
  | `saida=<caminho>` | `.lodge/result.json` | JSON de resultado, relativo à raiz do repositório |
  | `rodada=<N>` | `1` | rodada atual, inteiro ≥ 1 |
  | `max_rodadas=<M>` | `3` | limite de rodadas, inteiro ≥ 1 |
  | `modelo=<opus\|sonnet>` | `opus` | modelo do `spec-reviewer-heavy` |

  Os argumentos específicos de cada skill (`spec`, `base`) ficam na seção headless de cada uma.

- **Regras do modo headless** (valem para todas as skills):
  1. Nunca perguntar. Todo ponto que hoje pergunta vira um código de erro ou segue uma regra documentada.
  2. Ao iniciar, apagar o arquivo de `saida`, se existir. Assim o chamador nunca lê o resultado de uma execução anterior quando a atual morre no meio.
  3. Sempre terminar escrevendo o JSON, inclusive em erro. Escrever num arquivo temporário no mesmo diretório e renomear (`mv`), para nunca haver JSON pela metade.
  4. Nunca `git push`, `gh`, merge, troca de branch, `--no-verify`, `--amend` ou `reset`.
  5. Commitar só os arquivos que a skill criou ou alterou, com `git add <caminhos>` explícito, nunca `-A`. O arquivo de `saida` e o diretório dele nunca são commitados.
  6. Árvore suja no início (`git status --porcelain` com qualquer entrada fora do diretório de `saida`) → `error` com `dirty_worktree`, sem fazer nada.
  7. O resumo em texto continua no chat, mas o JSON é a única fonte para o chamador.
- **Regra de rodadas**: `rodada > max_rodadas` → `invalid_arguments`. Cada skill define o que faz quando `rodada == max_rodadas` e ainda haveria trabalho; nesse caso marca `round_limit_reached: true`.
- **Códigos de erro**: `invalid_arguments`, `dirty_worktree`, `spec_not_found`, `base_not_found`, `reviewer_unavailable`, `commit_failed`, `internal`.

1.2. **`schemas/result.schema.json`** (NOVO): JSON Schema (draft 2020-12) do resultado, com chaves em inglês, conforme o `AGENTS.md`:

```json
{
  "schema_version": 1,
  "kind": "pr_review | spec_review",
  "verdict": "approved | changes_requested | error",
  "round": 1,
  "max_rounds": 3,
  "round_limit_reached": false,
  "model": "opus | sonnet",
  "model_fallback": false,
  "spec_path": "docs/specs/02-foo.md | null",
  "base": "main | null",
  "head": "<sha do HEAD ao terminar>",
  "findings": [
    {
      "id": "C1",
      "severity": "critical | high | medium | low",
      "blocking": true,
      "file": "src/x.ts | null",
      "line": 42,
      "title": "...",
      "description": "...",
      "fix": "..."
    }
  ],
  "fix_spec_path": "docs/specs/03-fix-foo.md | null",
  "hardened_spec_path": "docs/specs/02-foo.md | null",
  "commits": ["<sha>"],
  "summary": "resumo em markdown, até 150 palavras",
  "error": { "code": "invalid_arguments", "message": "..." }
}
```

Invariantes:

- `error` é `null` se e só se `verdict != "error"`.
- `blocking` é `true` exatamente para `critical` e `high`.
- `approved` se e só se nenhum achado tem `blocking: true`.

`error` existe como terceiro veredito para que a falha da própria execução se distinga de "o código tem problemas". Sem ele, o chamador trataria uma queda como reprovação e geraria uma correção sem achados.

1.3. **`schemas/examples/`** (NOVO): exemplos válidos `pr-review.approved.json`, `pr-review.changes-requested.json` (com `fix_spec_path`), `spec-review.changes-requested.json` e `error.json`.

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `docs/headless.md` | **NOVO** — contrato do modo headless |
| `schemas/result.schema.json` | **NOVO** — schema do resultado |
| `schemas/examples/*.json` | **NOVO** — quatro exemplos |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| Contrato mudar depois que chamadores o adotarem | Médio | `schema_version` desde a v1; mudança incompatível sobe a versão |
| Exemplos divergirem das invariantes | Baixo | O Bloco 5 as valida com `jq` no `check.sh` |
| Skill não achar `docs/headless.md` | Médio | Caminho relativo ao diretório base da skill, informado pelo Claude Code; as regras críticas (1 a 6) são resumidas também em cada skill |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] `docs/headless.md` define ativação, argumentos comuns com padrões, as 7 regras, a regra de rodadas e os 7 códigos de erro.
- [ ] O schema declara todos os campos, com enums para `kind`, `verdict`, `model` e `severity`.
- [ ] Os quatro exemplos passam em `jq empty` e respeitam as invariantes.
- [ ] Nenhum arquivo cita ferramenta ou projeto específico.
- [ ] `bash scripts/check.sh` passa.

---

## BLOCO 2: Agent `spec-reviewer-heavy` em Opus

### Problema

O único revisor do plugin é o `spec-reviewer` (Sonnet), desenhado para um bloco e com só dois níveis de achado. A revisão final de um PR inteiro ou de uma spec precisa de um modelo diferente do que implementou (Haiku ou Sonnet no `run-spec`), para ter independência. Precisa também de uma saída com quatro severidades e localização, que vire o `findings` do JSON sem interpretação.

### Impacto hoje

- **Impacto no usuário**: a revisão final usa o mesmo modelo da implementação e deixa passar erros que esse modelo comete de forma sistemática.
- **Impacto no negócio**: o último filtro antes do merge manual é mais fraco do que poderia ser.
- **Severidade**: Média

> **Resumo**: falta um revisor independente e mais forte para o portão final.

### Estado atual do código

**`agents/spec-reviewer.md`**: frontmatter `model: sonnet` e `tools: Read, Grep, Glob, Bash`. O corpo restringe o Bash a comandos de leitura. A saída classifica achados como `bloqueante|importante`.

**`skills/run-spec/SKILL.md`**: usa `lodge:spec-reviewer` por bloco (Loop por nível, passo 2) e no diff completo da fase ("Fase pronta"). Esses usos **não mudam**.

O Agent tool aceita a sobrescrita `model` por chamada, o que permite trocar Opus por Sonnet sem um segundo agent.

### Solução proposta

0\. Ao concluir este bloco, rode `git add -A && git commit -m "feat(agents): add opus final reviewer"` antes de seguir para o próximo bloco.

2.1. **`agents/spec-reviewer-heavy.md`** (NOVO):

```yaml
---
name: spec-reviewer-heavy
description: Revisão final, somente leitura, de uma spec inteira ou do diff completo de um PR, com severidade por achado. Usado pelos modos headless do post-implementation-review e do spec-hardener. Nunca altera arquivos.
model: opus
tools: Read, Grep, Glob, Bash
---
```

2.2. Corpo do agent:

- **Restrições**: Bash só para `git diff`, `git log`, `git show`, `git status`, `git rev-parse`, `git ls-files` e os comandos de `verificar` que o chamador passar. Nunca edita, commita, troca de branch nem usa `gh`.
- **Entrada**:
  - `alvo` (`pr` ou `spec`) e o caminho da spec;
  - `base` (para `pr`);
  - os arquivos de convenção e as regras de domínio;
  - opcionalmente, specs de correção de rodadas anteriores.
- **Critérios**:
  - para `pr`: correção, integração, padrões, arquitetura, completude contra a spec e risco de regressão (a etapa 2 do `post-implementation-review`);
  - para `spec`: afirmações factuais, superfície de impacto, remendos, casos limite, completude e linhas de commit (a etapa 2 do `spec-hardener`);
  - nos dois: a regra de alto sinal (sem nits, na dúvida não reporte) e a regra de verificar cada achado contra o arquivo atual do disco.
- **Rodadas anteriores**: se receber specs de correção anteriores, confirma se cada achado delas foi resolvido e não repete achados já resolvidos.
- **Saída rígida**, uma linha por achado:

```
VEREDITO: APROVADO | MUDANÇAS NECESSÁRIAS
ACHADOS:
C1 | critical | arquivo:linha | título | descrição | correção
A1 | high | - | título | descrição | correção
FIM
```

- Use `-` quando não há arquivo ou linha.
- Escreva `|` dentro de um campo como `\|`.
- Sem achados, a linha é `ACHADOS: nenhum`.
- `APROVADO` se e só se não houver achado `critical` ou `high`.

2.3. **Seleção e fallback** (escritos no agent e repetidos nas skills dos Blocos 3 e 4):

- A skill chama `subagent_type: "lodge:spec-reviewer-heavy"`. Com `modelo=sonnet`, passa a sobrescrita `model: "sonnet"`.
- Se a chamada em Opus falhar (erro do tool, cota ou indisponibilidade) ou voltar sem a linha `FIM`, a skill repete **uma vez** com `model: "sonnet"` e marca `model_fallback: true`.
- Se a segunda também falhar → `error` com `reviewer_unavailable`.

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `agents/spec-reviewer-heavy.md` | **NOVO** — revisor final em Opus |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| Opus consumir rápido a cota do chamador | Médio | `modelo=sonnet` por argumento; o limite de rodadas restringe as chamadas |
| Saída fora do formato | Médio | Terminador `FIM` obrigatório; sem ele, a saída conta como falha e aciona o fallback |

**Risco total do bloco**: Baixo

### Critérios de aceite

- [ ] O agent existe com `name: spec-reviewer-heavy`, `model: opus` e as mesmas `tools` do `spec-reviewer`.
- [ ] O texto proíbe edição, commit, push, `gh` e troca de branch.
- [ ] O formato de saída tem as quatro severidades, a regra de escape e o terminador `FIM`.
- [ ] `agents/spec-reviewer.md` e o uso dele no `run-spec` não mudam.
- [ ] `bash scripts/check.sh` passa.

---

## ── Nível 1 (depois do nível 0) ──

## BLOCO 3: Modo headless no `post-implementation-review`

### Problema

A skill para esperando o usuário antes de gerar correções. Um chamador automático precisa que ela revise o PR contra a base, decida e, com achados bloqueantes, deixe a spec de correção commitada na própria branch do PR, pronta para o chamador implementar na mesma branch.

### Impacto hoje

- **Impacto no usuário**: cada revisão de PR exige uma sessão interativa e um "pode gerar a correção".
- **Impacto no negócio**: impede o ciclo revisão → correção → nova revisão sem humano até o merge.
- **Severidade**: Alta

> **Resumo**: é o bloco que torna a revisão de PR automatizável.

### Estado atual do código

**`skills/post-implementation-review/SKILL.md`**:

- "Entrada" (linha 36): cinco formas em linguagem natural.
- Etapa 1, passo 1.1, "Se o usuário deu uma branch": `git diff <base>...{branch}`.
- Linha 242: "AGUARDE o usuário revisar os achados antes de gerar correções."
- Etapa 5: gera `docs/specs/<NN>-fix-<slug>.md` com o próximo número livre, no formato do `spec-generator`, sem commit.
- Linha 325 ("Revisando trabalho ad hoc"): "Pergunte ao usuário qual era a intenção."
- "Regras de segurança" (linha 331), regra 1: "NUNCA gere correções sem apresentar os achados antes".

### Solução proposta

0\. Ao concluir este bloco, rode `git add -A && git commit -m "feat(post-implementation-review): add headless mode"` antes de seguir para o próximo bloco.

3.1. Nova seção **`## Modo headless`**, logo depois de "Entrada". Ela aponta para `<diretório base da skill>/../../docs/headless.md`, resume as regras 1 a 6 do contrato e define:

- **Argumentos próprios**: `base=<ref>` (obrigatório) e `spec=<caminho>` (opcional).
- **Fluxo**:
  1. **Preparar**: apagar o `saida` antigo e validar os argumentos.
     - `base` ausente, ou `rodada`/`max_rodadas` inválidos → `invalid_arguments`.
     - `git rev-parse --verify <base>` falha → `base_not_found`.
     - `spec` informada e inexistente → `spec_not_found`.
     - Árvore suja → `dirty_worktree`.
  2. **Escopo**: `<base>...HEAD`. O manifesto de mudanças da etapa 1 é montado sem perguntas.
  3. **Contexto de rodadas**: listar as specs de correção já commitadas na branch com `git log <base>..HEAD --diff-filter=A --name-only --format= -- 'docs/specs/*-fix-*.md'`.
  4. **Revisão**: chamar `lodge:spec-reviewer-heavy` com `alvo=pr`, `base`, `spec`, as convenções do repositório e as specs de correção anteriores, seguindo a seleção e o fallback do agent. Converter cada linha em `findings`.
  5. **Sem espera**: a etapa 4 imprime os achados no chat e segue direto.
  6. **Decidir**:
     - Nenhum achado bloqueante → `approved`. Achados médios e baixos ficam em `findings`, sem spec de correção.
     - Com bloqueantes e `rodada < max_rodadas` → etapa 5 automática, **só com os achados bloqueantes**. A spec de correção ganha, no cabeçalho, `**Origem**: revisão headless, rodada <N> de <M>` e, se houver, `**Spec original**: <spec>`. `<NN>` é o próximo número livre em `docs/specs/`, contando os arquivos da árvore de trabalho. Commit: `git add <spec de correção> && git commit -m "docs(specs): add fix spec for <slug>"`. Falha → `commit_failed`. Resultado: `changes_requested` com `fix_spec_path`.
     - Com bloqueantes e `rodada == max_rodadas` → `changes_requested` com `round_limit_reached: true`, sem spec de correção.
  7. **Resultado**: escrever o JSON com `kind: "pr_review"` e `head` = `git rev-parse HEAD` depois do eventual commit.

3.2. Ajustes no texto existente, sem mudar o fluxo interativo:

- **Linha 242**: acrescentar "No modo headless, siga a seção Modo headless em vez de aguardar."
- **Regra de segurança 1**: acrescentar a exceção do modo headless, em que os achados vão para o JSON e só os bloqueantes geram correção.
- **Caso ad hoc** (linha 325): no modo headless não pergunta. Sem `spec`, a intenção vem das mensagens de commit de `<base>..HEAD`, e isso fica registrado no `summary`.
- **Etapa 6** (tickets): nunca roda no modo headless.

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `skills/post-implementation-review/SKILL.md` | seção `## Modo headless`; exceções na linha 242, na regra 1, no caso ad hoc e na etapa 6 |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| Regressão no fluxo interativo | Médio | Tudo condicionado a `headless`; critério de aceite exige o texto interativo intacto |
| Ciclo infinito entre revisão e correção | Médio | `max_rodadas` com `round_limit_reached`; specs de correção anteriores entram como contexto do revisor |
| Commit de arquivos indevidos | Médio | `git add` só da spec de correção; o `saida` nunca entra |
| Correção gerada sobre achado falso | Médio | Só bloqueantes geram correção; regra de alto sinal no revisor; o merge segue manual |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] Sem `headless`, a etapa 4 continua aguardando o usuário, e as demais etapas não mudam.
- [ ] Com `headless`, nenhum passo pergunta, e todo caminho, inclusive de erro, termina com o JSON escrito depois de apagar o antigo.
- [ ] Cada código de erro aplicável (`invalid_arguments`, `base_not_found`, `spec_not_found`, `dirty_worktree`, `reviewer_unavailable`, `commit_failed`) tem a condição que o dispara descrita.
- [ ] A spec de correção só existe com achado bloqueante e `rodada < max_rodadas`, e é commitada sozinha.
- [ ] As specs de correção anteriores da branch são passadas ao revisor.
- [ ] `bash scripts/check.sh` passa.

---

## BLOCO 4: Modo headless no `spec-hardener`

### Problema

O `spec-hardener` pergunta qual spec usar quando não está claro e só imprime o resumo no chat. O chamador precisa endurecer uma spec informada, ter a reescrita commitada e saber se a spec está pronta para implementar ou depende de decisão humana.

### Impacto hoje

- **Impacto no usuário**: revisar a spec antes de implementar exige uma sessão interativa.
- **Impacto no negócio**: o portão de qualidade da spec fica fora do fluxo automatizado, e specs fracas chegam ao `run-spec`.
- **Severidade**: Média

> **Resumo**: completa as revisões automatizáveis dos dois lados da implementação.

### Estado atual do código

**`skills/spec-hardener/SKILL.md`**:

- Etapa 1 (linha 20): escolhe a spec pelo pedido, pela mais recente da sessão ou perguntando (linha 26).
- Etapa 4 (linha 135): sobrescreve o arquivo da spec original, sem commit.
- Etapa 5 (linha 229): resumo no chat com "Confiança: Pronta para implementar | Pronta com questões em aberto | Não pronta — precisa de decisão humana", a lista "Questões em aberto:" e, no fim, a oferta de percorrer um bloco.

### Solução proposta

0\. Ao concluir este bloco, rode `git add -A && git commit -m "feat(spec-hardener): add headless mode"` antes de seguir para o próximo bloco.

4.1. Nova seção **`## Modo headless`**, logo depois de "Quando esta skill roda". Ela aponta para `<diretório base da skill>/../../docs/headless.md`, resume as regras 1 a 6 e define:

- **Argumento próprio**: `spec=<caminho>`, obrigatório.
- **Fluxo**:
  1. **Preparar**: apagar o `saida` antigo.
     - `spec` ausente ou argumentos inválidos → `invalid_arguments`.
     - Spec inexistente → `spec_not_found`.
     - Árvore suja → `dirty_worktree`.
     - A etapa 1 nunca pergunta.
  2. **Análise**: as etapas 2 e 3 usam o `lodge:spec-reviewer-heavy` com `alvo=spec`, com seleção e fallback do agent. A sessão principal confere cada achado no código antes de aplicá-lo, pela regra de alto sinal.
  3. **Reescrita**: a etapa 4 sobrescreve a spec. Se o arquivo mudou: `git add <spec> && git commit -m "docs(specs): harden <slug>"`. Falha → `commit_failed`. Sem mudança, sem commit.
  4. **Veredito**, a partir da "Confiança" da etapa 5:

     | Confiança | `verdict` | `findings` |
     |---|---|---|
     | Pronta para implementar | `approved` | mudanças aplicadas, como `medium` com `blocking: false` |
     | Pronta com questões em aberto | `changes_requested` | cada questão em aberto vira um achado `high` |
     | Não pronta — precisa de decisão humana | `changes_requested` | cada decisão pendente vira um achado `critical` |

     O que o hardener já corrigiu na reescrita não bloqueia, porque já está na spec. Só bloqueia o que exige decisão humana.
  5. **Rodadas**: `changes_requested` com `rodada == max_rodadas` marca `round_limit_reached: true`. A reescrita é aplicada mesmo assim.
  6. **Resultado**: JSON com `kind: "spec_review"`, `hardened_spec_path` (a spec, ou `null` se não mudou) e `fix_spec_path: null`. A oferta final de percorrer um bloco não é feita.

4.2. Na etapa 1, acrescentar "No modo headless, use o argumento `spec`; nunca pergunte."

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `skills/spec-hardener/SKILL.md` | seção `## Modo headless`; etapa 1 e oferta final condicionadas |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| Reescrita automática apagar decisões do autor | Médio | Commit isolado e reversível, visível no diff do PR |
| Regressão no fluxo interativo | Baixo | Tudo condicionado a `headless` |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] Sem `headless`, as etapas 1 e 5 são as de hoje.
- [ ] Com `headless`, nenhum passo pergunta, e todo caminho termina com o JSON escrito.
- [ ] A tabela de veredito está na skill.
- [ ] Há commit só quando a spec muda, contendo apenas a spec.
- [ ] `bash scripts/check.sh` passa.

---

## ── Nível 2 (depois do nível 1) ──

## BLOCO 5: Documentação, verificação estrutural e versão 1.1.0

### Problema

Quem integra o lodge precisa de um ponto de entrada com os comandos e o ciclo recomendado. O `check.sh` precisa garantir que os exemplos respeitam as invariantes do contrato. A versão do plugin precisa subir para o `/plugin update` buscar a nova capacidade.

### Impacto hoje

- **Impacto no usuário**: sem documentação, o chamador descobre o contrato lendo as skills.
- **Impacto no negócio**: exemplos e contrato podem divergir em silêncio, e o plugin instalado continua em 1.0.0.
- **Severidade**: Média

> **Resumo**: fecha a entrega e protege o contrato contra regressão.

### Estado atual do código

**`README.md`**: seções "Uso" (linha 45) e "Contrato de comandos" (linha 52). Não menciona o modo headless.

**`scripts/check.sh`**: valida todo `*.json` com `jq empty` (item 1), frontmatter de skills e agents (item 2), placeholders (item 3), termos proibidos em `agents` e `skills` (item 4) e marcadores de template (item 5). Os erros saem no formato `arquivo:linha: motivo`, e o script sai com 1.

**`.claude-plugin/plugin.json`**: `"version": "1.0.0"`.

**`docs/specs/EXECUCAO.md`**: registro por bloco.

### Solução proposta

0\. Ao concluir este bloco, rode `git add -A && git commit -m "feat(lodge-plugin): release 1.1.0"` antes de seguir para o próximo bloco.

5.1. **`README.md`**: nova seção `## Modo headless`, depois de "Uso", com:

- os comandos:

  ```
  claude -p "/lodge:spec-hardener headless spec=docs/specs/02-foo.md"
  claude -p "/lodge:post-implementation-review headless base=main spec=docs/specs/02-foo.md rodada=1 max_rodadas=3"
  ```

- o ciclo recomendado para o chamador, na branch do PR:
  1. revisar o PR;
  2. com `fix_spec_path`, implementar a spec de correção na mesma branch, com o mecanismo do próprio chamador;
  3. fazer push;
  4. revisar de novo com `rodada+1`;
  5. ao receber `round_limit_reached` ou `error`, escalar para um humano;
- o link para `docs/headless.md`;
- a nota de que push, comentários no PR e merge são responsabilidade do chamador, e que o diretório de `saida` deve estar no `.gitignore` do repositório alvo.

5.2. **`scripts/check.sh`**: novo item 6, só com `jq`, sem dependência nova. Para cada `schemas/examples/*.json`, validar:

- os campos obrigatórios presentes;
- `schema_version == 1`;
- `kind`, `verdict` e `severity` nos enums;
- `error` não nulo se e só se `verdict == "error"`;
- `blocking == (severity in ["critical","high"])`;
- `approved` sem achado bloqueante.

O item verifica também que `docs/headless.md`, `schemas/result.schema.json` e `agents/spec-reviewer-heavy.md` existem. Erros no formato `arquivo:linha: motivo`.

5.3. **`.claude-plugin/plugin.json`**: `"version": "1.1.0"`.

5.4. **`docs/specs/EXECUCAO.md`**: registro do bloco com os comandos executados e o teste negativo do item 6. Em "Não verificado", a execução real de `claude -p` das duas skills, se o CLI não estiver disponível no ambiente.

### Arquivos afetados

| Arquivo | Mudança |
|---------|---------|
| `README.md` | seção `## Modo headless` |
| `scripts/check.sh` | item 6: invariantes dos exemplos e existência dos arquivos |
| `.claude-plugin/plugin.json` | versão 1.1.0 |
| `docs/specs/EXECUCAO.md` | registro do bloco |

### Avaliação de risco

| Risco | Nível | Mitigação |
|-------|-------|-----------|
| Regra nova do `check.sh` com falso positivo ou negativo | Baixo | Teste negativo com um exemplo inválido temporário, não commitado, registrado no `EXECUCAO.md` |
| O README citar projeto específico | Baixo | Usar só "chamador" |

**Risco total do bloco**: Baixo

### Critérios de aceite

- [ ] O README documenta os dois comandos, o ciclo, o `.gitignore` do `saida` e a responsabilidade do chamador.
- [ ] `check.sh` falha com `arquivo:linha: motivo` para um exemplo `approved` com achado bloqueante e para um com `error` nulo em `verdict: "error"`, e passa com os exemplos commitados.
- [ ] `plugin.json` está em `1.1.0`.
- [ ] O `EXECUCAO.md` registra os comandos e o que ficou sem verificar.
- [ ] `bash scripts/check.sh` passa.
