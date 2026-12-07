# SPEC: Lodge — plugin do fluxo de specs e bootstrap de repositórios

**Versão**: 1.0
**Data**: 2026-12-07
**Status**: Rascunho
**Fonte**: sessão de grill no WatsonBrain ("novos repositórios devem ter um AGENTS.md e as coisas do Claude que eu sempre uso, como o run spec").

---

## Resumo

O fluxo de specs vive espalhado. `spec-generator`, `spec-hardener` e `post-implementation-review` estão em `~/.claude/skills/`, só nesta máquina e ainda como templates com `[TODO]` não preenchidos. A skill `run-spec` e os cinco agents `spec-*` existem só no WatsonBrain (`.claude/`), com comandos `npm` e regras do Watson escritos no texto. Um repositório novo não consegue rodar uma spec e não nasce com `AGENTS.md`.

O **Lodge** é um plugin do Claude Code no repositório `mreidt/lodge`, com marketplace próprio. Ele empacota o fluxo inteiro (gerar, endurecer, rodar, revisar e abrir PR) e traz a skill `lodge-repo`, que prepara um repositório: `AGENTS.md` com o contrato de comandos, `CLAUDE.md` de uma linha, `docs/specs/EXECUCAO.md` e a declaração do plugin em `.claude/settings.json`.

São 6 blocos (1 a 6), em 3 fases. Ao final, `/plugin install lodge@lodge` numa máquina limpa deixa `/lodge:lodge-repo` e `/lodge:run-spec` funcionando em qualquer stack.

Decisões:

| Tema | Decisão |
|---|---|
| Distribuição | Plugin no repositório `mreidt/lodge` (`git@github.com:mreidt/lodge.git`), com `.claude-plugin/marketplace.json`. Desenvolvimento com o marketplace apontando para o clone local `~/workspace/lodge` |
| Nomes | Plugin e marketplace `lodge`; skill de bootstrap `lodge-repo`, chamada como `/lodge:lodge-repo` |
| Conteúdo | Skills `run-spec`, `spec-generator`, `spec-hardener`, `post-implementation-review`, `lodge-repo`. Agents `spec-implementer-heavy`, `spec-implementer-light`, `spec-reviewer`, `spec-test-runner`, `spec-pr-creator` |
| Comandos de cada repositório | Seção `## Comandos de validação` do `AGENTS.md`, tabela `Chave \| Comando`. Os agents não têm comando de ferramenta escrito no texto: recebem os comandos no perfil montado pelo `run-spec` |
| Chaves do contrato | `format:check`, `lint`, `typecheck`, `test`, `test:integration`, `e2e`, `validate`. A interface é o código de saída (0 passa). `n/a (<motivo>)` pula a chave. `pendente` = o comando ainda não existe. Chave ausente → aviso e detecção por manifesto |
| Descoberta da stack | Repositório com código: detectar pelos manifestos e confirmar. Repositório vazio: perguntar o objetivo e sugerir a stack por uma tabela de perfis |
| Repositório vazio | O bootstrap só documenta: stack escolhida, contrato todo `pendente` e o rascunho `docs/specs/01-scaffold.md`. Não roda gerador nem cria tooling |
| `AGENTS.md` gerado | Fixo: fluxo de specs, `EXECUCAO.md`, branches `spec/<NN-slug>/fase-N`, Conventional Commits, contrato. Default trocável: idioma (código em inglês, docs em pt-BR, UI perguntada). Por projeto: stack e regras de domínio (vazias, com comentário-guia) |
| Idioma do plugin | Skills, agents, specs geradas e README em pt-BR; identificadores, comandos e caminhos em inglês |
| Formato de spec | Cabeçalhos em pt-BR, iguais aos das specs do WatsonBrain (`Resumo`, `Mapa de dependências`, `Problema`, `Impacto hoje`, `Estado atual do código`, `Solução proposta`, `Arquivos afetados`, `Avaliação de risco`, `**Risco total do bloco**`, `Critérios de aceite`). O `spec-generator` gera nesse formato e o `run-spec` exige esse formato |
| Atualização | Repositórios usam sempre a última versão do plugin, sem pin |
| Commits | Conventional Commits, um commit por bloco, sem trailer `Co-Authored-By` de IA |

### Como executar esta spec

1. **Pré-requisito:** commitar esta spec em `main` (`docs: add lodge plugin spec`) e fazer push, para existir uma base no remoto.
2. **Fase 1 sem `run-spec`.** Os agents atuais do WatsonBrain têm `npm run typecheck` e `npm run lint` escritos no texto e falhariam neste repositório, que não tem `package.json`. A Fase 1 é implementada numa sessão comum, bloco a bloco, na branch `spec/01-lodge-plugin/fase-1`, com um commit por bloco (a linha do passo 0) e PR manual ao final.
3. **Depois do merge da Fase 1:** instalar o plugin pelo marketplace local (`/plugin marketplace add ~/workspace/lodge` e `/plugin install lodge@lodge`) e rodar as Fases 2 e 3 com `/lodge:run-spec docs/specs/01-lodge-plugin.md fase 2` (e depois `fase 3`).

---

## Perfil de execução

| Chave | Comando |
|---|---|
| `format:check` | n/a (só Markdown, JSON e um script bash; estrutura coberta por `scripts/check.sh`) |
| `lint` | `bash scripts/check.sh` |
| `typecheck` | n/a (sem código compilado) |
| `test` | `bash scripts/check.sh` |
| `test:integration` | n/a |
| `e2e` | n/a |
| `validate` | `bash scripts/check.sh` |

---

## Mapa de dependências

```
Fase 1 — Plugin com o fluxo atual, genérico (manual, sem run-spec)
Nível 0:
└── Bloco 1 (Esqueleto do plugin e verificação) — sem dependências
Nível 1:
├── Bloco 2 (run-spec e agents guiados pelo contrato) ← depende do 1
└── Bloco 3 (Skills de spec ajustadas ao Lodge) ← depende do 1

Fase 2 — Skill lodge-repo (depende da Fase 1)
Nível 2:
└── Bloco 4 (lodge-repo: repositório com código) ← depende do 2 (contrato e tabela de detecção do run-spec)
Nível 3:
└── Bloco 5 (lodge-repo: repositório vazio e perfis de stack) ← depende do 4 (mesmo SKILL.md) e do 3 (formato de spec)

Fase 3 — Documentação e prova de instalação (depende da Fase 2)
Nível 4:
└── Bloco 6 (README, instalação e teste de ponta a ponta) ← depende do 5
```

> O número do bloco é a ordem de implementação. Blocos 2 e 3 tocam pastas diferentes e podem ser feitos em qualquer ordem; os dois acrescentam uma entrada no fim de `docs/specs/EXECUCAO.md`, o que gera no máximo um conflito trivial de append.

---

## ── Fase 1 ──

## BLOCO 1: Esqueleto do plugin e verificação

### Problema

O repositório `~/workspace/lodge` não tem manifesto de plugin, marketplace, convenções nem forma de checar se o plugin está bem formado.

### Impacto hoje

Nada do Lodge pode ser instalado, e os blocos seguintes não têm um comando de verificação para rodar.

### Estado atual do código

- `~/workspace/lodge`: remoto `origin` = `git@github.com:mreidt/lodge.git`; branch `main` sem commits; só esta spec em `docs/specs/` (não rastreada até o pré-requisito de execução).

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "feat(plugin): scaffold lodge plugin and marketplace"`.

1. **Manifestos.** Conferir o formato atual na documentação de plugins do Claude Code antes de escrever; se divergir do que segue, seguir a documentação e registrar a divergência no `EXECUCAO.md`.
   - `.claude-plugin/plugin.json`: `name: "lodge"`, `version: "0.1.0"`, `description`, `author: { "name": "Matheus Eidt" }`, `repository`. Sem caminhos explícitos: o plugin usa as pastas padrão `skills/` e `agents/` na raiz.
   - `.claude-plugin/marketplace.json`: `name: "lodge"`, `owner: { "name": "Matheus Eidt" }`, `plugins: [{ "name": "lodge", "source": "./", "description": … }]`.

2. **Pastas.** `skills/`, `agents/` e `templates/`, cada uma com `.gitkeep` enquanto vazia.

3. **`scripts/check.sh`** (bash, `set -euo pipefail`, dependência única `jq`; sem `jq` → mensagem clara e saída 2):
   - `jq empty` em todo `*.json` versionado (`git ls-files '*.json'`).
   - Todo `skills/*/SKILL.md` e `agents/*.md` começa com frontmatter YAML (`---` na linha 1, `---` de fechamento) contendo `name:` e `description:` não vazios. Em `skills/`, `name` = nome da pasta; em `agents/`, `name` = nome do arquivo sem `.md`.
   - Nenhum `[TODO` (placeholder de template) em `skills/` e `agents/`.
   - **Termos proibidos**, com escopo:
     - em `agents/` e `skills/run-spec/`: `npm run`, `npm test`, `.nvmrc` (sem distinção de maiúsculas);
     - em `agents/` e `skills/`: `watson`, `corvus` (sem distinção de maiúsculas), `ownerId`, `apps/api`, `v2/*` e a regex `\b[a-z]+Cents\b` (com distinção de maiúsculas, para não pegar palavras comuns).
     - Exceção por linha com o marcador `<!-- check:allow -->`. `docs/` e `README.md` ficam fora da busca.
   - Cada falha imprime `arquivo:linha: motivo`; o script roda todas as checagens antes de sair. Saída 0 com uma linha de resumo (`ok: N skills, M agents, K json`), 1 com falhas.

4. **`AGENTS.md` do Lodge** (à mão, já no formato que o Bloco 4 gera): stack (plugin do Claude Code em Markdown + JSON, verificação em bash), idioma (pt-BR em skills, agents e docs; identificadores em inglês), regras de domínio (nenhum agent ou skill de fluxo genérico cita ferramenta ou projeto específico; comandos sempre vêm do perfil), fluxo de specs, commits e `## Comandos de validação` igual ao **Perfil de execução** desta spec. `CLAUDE.md` de uma linha apontando para o `AGENTS.md` e para `docs/specs/EXECUCAO.md`.

5. **`docs/specs/EXECUCAO.md`**: cabeçalho e a entrada do Bloco 1 (comandos rodados e resultado real).

6. **`.gitignore`**: `.claude/worktrees/`, `.claude/scratch/`, `.DS_Store`.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `.claude-plugin/plugin.json` | **NOVO** |
| `.claude-plugin/marketplace.json` | **NOVO** |
| `skills/.gitkeep`, `agents/.gitkeep`, `templates/.gitkeep` | **NOVO** |
| `scripts/check.sh` | **NOVO** (executável) |
| `AGENTS.md`, `CLAUDE.md`, `.gitignore` | **NOVO** |
| `docs/specs/EXECUCAO.md` | **NOVO** |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Formato do manifesto diferente do que o Claude Code espera | Média | Conferir a documentação; `/plugin marketplace add ~/workspace/lodge` ao fim do bloco e registrar o resultado |
| Falso positivo em termo proibido | Baixa | Escopo por pasta, regex com distinção de maiúsculas para `Cents` e marcador `check:allow` |

**Risco total do bloco**: Baixo

### Critérios de aceite

- [ ] `bash scripts/check.sh` sai com 0 no repositório limpo e imprime o resumo.
- [ ] Com um `agents/x.md` temporário contendo `npm run test`, o script sai com 1 e mostra `agents/x.md:<linha>`; com `skills/x/SKILL.md` sem `description:`, idem. Verificação manual descrita no `EXECUCAO.md`; os arquivos temporários não são commitados.
- [ ] JSON inválido em qualquer manifesto faz o script sair com 1.
- [ ] As palavras `percentes` e `recents` em `skills/` não disparam a regra de `Cents`.
- [ ] `/plugin marketplace add ~/workspace/lodge` aceita o marketplace (resultado registrado).
- [ ] `AGENTS.md` tem `## Comandos de validação` com as sete chaves.

---

## BLOCO 2: run-spec e agents guiados pelo contrato

### Problema

Os agents `spec-*` têm comandos e regras do Watson escritos no texto, e a skill `run-spec` despacha os agents pelo nome sem namespace. Copiados como estão, quebram em qualquer outro repositório e não são encontrados dentro do plugin.

### Impacto hoje

Só o WatsonBrain consegue rodar uma spec. Num repositório Python ou Rust, o implementador rodaria `npm run typecheck` e falharia em todo bloco.

### Estado atual do código

Origem: `~/workspace/WatsonBrain/.claude/`. Os arquivos de origem são a fonte da verdade; esta seção resume o que muda.

- `skills/run-spec/SKILL.md` (148 linhas): já monta um **perfil do projeto** (`verificar`, `testar`, `testes_extras`, `validar`, `toolchain`, `convencoes`, `areas_sensiveis`, `template_pr`, `idioma`) a partir de: 1) `## Perfil de execução`/`## Comandos` na spec; 2) arquivos de convenção (`AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `docs/CONVENTIONS.md`); 3) tabela de detecção por manifesto (linhas 34–40). Restos específicos: exemplo `spec/corvus-m1.md` (linha 18). Os `subagent_type` usados (`spec-implementer-light`, `spec-implementer-heavy`, `spec-reviewer`, `spec-test-runner`, `spec-pr-creator`) não têm prefixo de plugin.
- `agents/spec-implementer-heavy.md` e `agents/spec-implementer-light.md` (30 linhas cada, iguais fora `description` e `model`): regra 1 lê `AGENTS.md` e `docs/CONVENTIONS.md`; regra 3 cita `*Cents`, `ownerId`, idempotência e auditoria; regra 5 roda `npm run typecheck` e `npm run lint`; regra 7 fixa `docs/specs/EXECUCAO.md`; regra 8 cita `.nvmrc` e `v24`.
- `agents/spec-reviewer.md` (35 linhas): Bash só para git de leitura e `npm run typecheck`/`lint`; item 3 cita `ownerId`; item 4 cita `apps/api/src/lib/transaction.ts`; saída `VERIFICAÇÃO: typecheck=<ok|falhou> lint=<ok|falhou>`.
- `agents/spec-test-runner.md` (32 linhas): Bash para "os comandos `npm` indicados"; regra 2 cita `.nvmrc`.
- `agents/spec-pr-creator.md` (33 linhas): `description` cita `v2/*`; passo 2 roda `npm run validate`; passo 3 cita `deploy/`, `scripts/ops`, `test:proxy-maintenance`; título de exemplo `feat(v2): …`; passo 5 cita "PRs em sequência" no `AGENTS.md`.

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "feat(run-spec): port run-spec and spec agents driven by the commands contract"`.

1. **Copiar** os seis arquivos para `skills/run-spec/SKILL.md` e `agents/spec-*.md` e remover os `.gitkeep` de `skills/` e `agents/`. Generalizar como segue.

2. **`run-spec`: perfil a partir do contrato.**
   - Fonte 2 cita explicitamente `## Comandos de validação` do `AGENTS.md` (tabela `Chave | Comando`), além de `## Perfil de execução` e `## Comandos`. Quando a spec e o `AGENTS.md` definem a mesma chave, vale a spec (ordem atual).
   - Mapeamento, documentado numa tabela na skill:
     - `verificar` = `format:check`, `lint`, `typecheck`, nessa ordem, sem os `n/a`;
     - `testar` = `test`;
     - `testes_extras` = `test:integration` e `e2e`, rodados na integração da fase e, por bloco, quando o bloco tocar a área que a spec ou o `AGENTS.md` indicarem;
     - `validar` = `validate`; se `n/a` ou ausente, `verificar` + `testar` + `testes_extras`.
   - Comandos iguais em chaves diferentes (ex.: o mesmo script em `lint` e `test`) rodam uma vez só por etapa.
   - `n/a (<motivo>)` → chave pulada e citada no plano. `pendente` → tratada como ausente.
   - Chave ausente ou `pendente` → detecção por manifesto (tabela atual), com uma linha no plano: "`<chave>` não está no contrato do `AGENTS.md`; usei `<comando>` detectado". `verificar` ou `testar` sem contrato e sem detecção → **pare e pergunte** (regra atual).
   - Novo item do perfil: `regras_dominio`, o texto da seção `## Regras de domínio` do `AGENTS.md` (sem os comentários HTML), repassado a implementadores e revisor.
   - Exemplo neutro no lugar de `spec/corvus-m1.md`: `specs/minha-feature.md`.
   - "Formato esperado da spec" lista os cabeçalhos exatos da tabela de decisões desta spec.

3. **`run-spec`: namespace.** Todo `subagent_type` vira `lodge:spec-implementer-light`, `lodge:spec-implementer-heavy`, `lodge:spec-reviewer`, `lodge:spec-test-runner`, `lodge:spec-pr-creator`. Conferir na documentação de plugins o formato do nome de agents de plugin; se for outro, usar o documentado em todas as ocorrências.

4. **Implementadores (heavy e light).**
   - Regra 1: ler os arquivos de `convencoes` do perfil e só o bloco indicado.
   - Regra 3: seguir o padrão do código ao redor, o `idioma` e as `regras_dominio` do perfil. Sem `*Cents` e `ownerId`.
   - Regra 5: rodar e deixar verdes os comandos de `verificar` do perfil, na ordem; `verificar` vazio → registrar "sem verificação estática" e seguir. Não rodar `testar` nem `testes_extras` (regra atual).
   - Regra 7: registrar no `registro` do perfil.
   - Regra 8: falha por versão de ferramenta → usar o `toolchain` do perfil e reportar. Sem `.nvmrc` nem caminho de Node.
   - Regras 2, 4, 6 e 9 e a seção de saída ficam como estão.

5. **`spec-reviewer`.**
   - Bash: `git diff`, `git log`, `git show`, `git status` e os comandos de `verificar` do perfil.
   - Item 3: isolamento de dados por dono quando o projeto tiver esse conceito, validação de entrada, segredos em log ou resposta, rotas públicas, mais as `regras_dominio`.
   - Item 4: transações, travas e migrations no padrão do código existente. Sem caminho fixo.
   - Saída: `VERIFICAÇÃO: <chave>=<ok|falhou> …` para cada chave de `verificar`; `verificar` vazio → `VERIFICAÇÃO: nenhuma`.
   - `APROVADO` exige todas as chaves de `verificar` em `ok`.

6. **`spec-test-runner`.** Bash para `cd`, git de leitura e os comandos passados pelo orquestrador, sem citar `npm`. Regra 2 usa o `toolchain` do perfil.

7. **`spec-pr-creator`.**
   - `description`: push só de branches com o `prefixo` do perfil.
   - Passo 2: roda `validar` do perfil.
   - Passo 3: se o `AGENTS.md` listar comandos extras por pasta, rodar os das pastas que a fase tocou. Sem `deploy/` nem `test:proxy-maintenance`.
   - Título de exemplo: `feat(<escopo>): fase <N> — <nome>`.
   - Passo 5: base do PR sempre informada pelo orquestrador; sem ela, parar e perguntar. Sem referência a "PRs em sequência".
   - Corpo: `template_pr` do perfil; sem template, as seções atuais (`O que muda`, `Por quê`, `Verificação`, `Migrations` quando houver, `Não concluído`).

8. **Equivalência com a origem.** Entrada no `EXECUCAO.md` com uma tabela `Arquivo | Regra da origem | Destino | Motivo` cobrindo cada regra removida ou trocada.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `skills/run-spec/SKILL.md` | **NOVO** (porte, contrato, namespace) |
| `agents/spec-implementer-heavy.md`, `agents/spec-implementer-light.md` | **NOVO** (porte genérico) |
| `agents/spec-reviewer.md`, `agents/spec-test-runner.md`, `agents/spec-pr-creator.md` | **NOVO** (porte genérico) |
| `skills/.gitkeep`, `agents/.gitkeep` | Removidos |
| `docs/specs/EXECUCAO.md` | Registro e tabela de equivalência |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Perder comportamento que funciona no WatsonBrain | Alta | Tabela de equivalência regra a regra; o revisor compara com `WatsonBrain/.claude/` |
| Namespace errado: o orquestrador não acha os agents | Média | Conferir a documentação; o Bloco 6 executa um despacho real |
| Agent roda comando destrutivo vindo do `AGENTS.md` | Média | Comandos só das chaves do contrato; as proibições de git (sem push, sem commit no revisor e no test-runner) continuam no texto dos agents |
| `model`/`tools` do frontmatter ignorados em agents de plugin | Média | Conferir a documentação; registrar o comportamento no `EXECUCAO.md` |

**Risco total do bloco**: Alto (núcleo do fluxo; executa comandos externos)

### Critérios de aceite

- [ ] `bash scripts/check.sh` sai com 0, sem `check:allow` nos arquivos deste bloco.
- [ ] Nenhum agent nem o `run-spec` contém comando de ferramenta específica fora da tabela de detecção por manifesto.
- [ ] `run-spec` documenta o mapeamento contrato → perfil e o tratamento de `n/a`, `pendente`, chave ausente e comando repetido.
- [ ] Todo `subagent_type` usa o namespace do plugin.
- [ ] Os dois implementadores são iguais fora `description` e `model` (`diff` registrado).
- [ ] Tabela de equivalência no `EXECUCAO.md` cobre todos os itens listados em "Estado atual do código".

---

## BLOCO 3: Skills de spec ajustadas ao Lodge

### Problema

`spec-generator`, `spec-hardener` e `post-implementation-review` estão só em `~/.claude/skills/` e ainda são templates genéricos: têm `[TODO]` de idioma, de agente implementador e de contexto de produto, citam Cursor e geram cabeçalhos em inglês.

### Impacto hoje

As skills não vão para outra máquina nem para sessões na nuvem. O idioma e o formato da spec dependem de quem roda a skill lembrar de pedir pt-BR, e o `run-spec` exige cabeçalhos em pt-BR.

### Estado atual do código

- `~/.claude/skills/spec-generator/SKILL.md` (463 linhas): `[TODO]` nas linhas 7, 21, 117 e 367; cita Cursor (9, 154); formato de saída com cabeçalhos em inglês (`Dependency Map`, `Risk Assessment` etc.); Fase 6 cria tickets num sistema externo.
- `~/.claude/skills/spec-hardener/SKILL.md` (340 linhas): `[TODO]` na 23; cita Cursor (8); cita `spec-generator` (3, 9, 30); exige "exatamente o mesmo formato do spec-generator".
- `~/.claude/skills/post-implementation-review/SKILL.md` (457 linhas): frontmatter `name: post-implementation-reviewer` (diferente da pasta); `[TODO]` nas linhas 8, 26, 30, 32, 64 e 339 (idioma, contexto do produto, padrões do time); cita Cursor (3, 10) e `spec-generator` (328).
- Nenhuma das três cita Watson, `npm run`, `docs/specs` ou `EXECUCAO`.

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "feat(skills): bundle spec generator, hardener and post-implementation review"`.

1. Copiar as três pastas para `skills/` e ajustar:
   - **Idioma**: resolver os `[TODO]` de idioma com "pt-BR; comandos, caminhos, identificadores e valores literais sem tradução".
   - **Agente implementador**: trocar Cursor por "Claude Code via `/lodge:run-spec`".
   - **Contexto do produto e padrões do time** (`post-implementation-review`): em vez de texto fixo, "leia o `AGENTS.md` (stack, regras de domínio, comandos de validação) e os demais arquivos de convenção do repositório". Rodar os comandos do contrato quando a revisão precisar de verificação objetiva.
   - **Tickets** (`spec-generator`): manter a fase só quando o usuário pedir, sem propriedades de sistema específico; remover o `[TODO]`.
   - **Referências cruzadas**: `spec-generator`, `spec-hardener` e `run-spec` citados como `/lodge:<nome>`.
   - `name` de `post-implementation-review` = `post-implementation-review`.
   - Remover o bloco "Adaptable template" do topo das skills que o tiverem.
2. **Formato de spec único.** O formato de saída do `spec-generator` passa a ser o da tabela de decisões (cabeçalhos em pt-BR, `## ── Nível N ──`, `**Risco total do bloco**`, passo 0 com a linha de commit, `## Perfil de execução` opcional). O `spec-hardener` continua exigindo "o mesmo formato do spec-generator". Conferir por leitura que o formato bate, item a item, com o "Formato esperado da spec" do `run-spec` do Bloco 2 (ou da origem no WatsonBrain, se o Bloco 2 ainda não estiver feito) e registrar.
3. Não apagar as cópias de `~/.claude/skills/` (passo manual documentado no Bloco 6).

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `skills/spec-generator/SKILL.md` | **NOVO** (cópia ajustada; formato pt-BR) |
| `skills/spec-hardener/SKILL.md` | **NOVO** (cópia ajustada) |
| `skills/post-implementation-review/SKILL.md` | **NOVO** (cópia ajustada; `name` corrigido; contexto via `AGENTS.md`) |
| `docs/specs/EXECUCAO.md` | Registro do bloco |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Formato gerado diverge do que o `run-spec` aceita | Média | Conferência item a item registrada; o Bloco 5 usa o mesmo formato no template de scaffold |
| Skills duplicadas (global e plugin) com gatilhos iguais | Baixa | Temporário; o Bloco 6 documenta a remoção das globais |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] As três skills estão em `skills/`, sem `[TODO` e sem citar Cursor; `check.sh` sai com 0.
- [ ] O formato de saída do `spec-generator` usa os cabeçalhos em pt-BR da tabela de decisões.
- [ ] A conferência de formato contra o `run-spec` está registrada no `EXECUCAO.md`.
- [ ] `post-implementation-review` lê o contexto do projeto pelo `AGENTS.md`, sem texto de produto fixo.

---

## ── Fase 2 ──

## BLOCO 4: lodge-repo — repositório com código

### Problema

Não existe forma padronizada de preparar um repositório para o fluxo. Cada `AGENTS.md` é escrito à mão, e os comandos não seguem contrato.

### Impacto hoje

Num repositório novo, o `run-spec` cai sempre na detecção por manifesto, sem regras de domínio nem convenção de branch e commit.

### Estado atual do código

- `templates/` vazia (Bloco 1). `skills/run-spec/SKILL.md` (Bloco 2) tem a tabela de detecção por manifesto e o mapeamento contrato → perfil.
- Referência de estrutura: `~/workspace/WatsonBrain/AGENTS.md` (seções de stack, idioma e regras de domínio). Usar só a estrutura, não as regras do Watson.

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "feat(lodge-repo): bootstrap AGENTS.md from the detected stack"`.

1. **`templates/AGENTS.md.tmpl`**, com marcadores `{{nome}}` e estas seções, nesta ordem:
   - `# AGENTS.md — convenções do {{projeto}}` e um parágrafo de uso.
   - `## Stack e estrutura` — `{{stack}}`.
   - `## Idioma` — código, identificadores e comentários técnicos em inglês; docs em pt-BR; UI e mensagens ao usuário em `{{idioma_ui}}`.
   - `## Regras de domínio` — vazia, com comentário HTML orientando o conteúdo (unidades, isolamento de dados, invariantes de negócio).
   - `## Fluxo de specs` — specs em `docs/specs/`, progresso em `docs/specs/EXECUCAO.md`, geração com `/lodge:spec-generator`, revisão com `/lodge:spec-hardener`, execução com `/lodge:run-spec`, branches `spec/<NN-slug>/fase-N`, PRs empilhados por fase.
   - `## Commits` — Conventional Commits, um commit por bloco, sem trailer `Co-Authored-By` de IA.
   - `## Comandos de validação` — `{{comandos}}` (tabela `Chave | Comando` com as sete chaves) e a nota sobre código de saída, `n/a (<motivo>)` e `pendente`.

2. **`templates/CLAUDE.md.tmpl`**: uma linha apontando para o `AGENTS.md` e para `docs/specs/EXECUCAO.md`.

3. **`templates/EXECUCAO.md.tmpl`**: cabeçalho e instrução de como registrar cada bloco (data, bloco, comandos rodados, resultado real).

4. **`skills/lodge-repo/SKILL.md`**, fluxo:
   1. Confirmar que está na raiz de um repositório git (`git rev-parse --show-toplevel`). Fora de um repositório → parar e sugerir `git init`.
   2. Já existe `AGENTS.md` → **não sobrescrever**. Comparar com o template, mostrar seções e chaves do contrato que faltam e propor um diff, aplicado só com confirmação. O mesmo vale para `CLAUDE.md` existente: se não apontar para o `AGENTS.md`, propor acrescentar a linha.
   3. Detectar stacks pelos manifestos e lockfiles (mesma tabela do `run-spec`), inclusive monorepo com várias stacks. Nenhum manifesto → fluxo de repositório vazio (Bloco 5).
   4. Montar a tabela de comandos a partir **do que existe de fato**: scripts do `package.json` (com o gerenciador do lockfile), alvos de `Makefile`/`justfile`, ferramentas configuradas em `pyproject.toml`, `Cargo.toml`, `go.mod`. Comando que não existe → `pendente`, nunca inventado. Linguagem em que o build já checa tipos → `typecheck: n/a (coberto pelo build)`.
   5. Os presets por linguagem (TS/Node, Python, Rust, Go) ficam na skill como **referência para conferir** os comandos detectados, não para preencher às cegas.
   6. Perguntar só o que faltar, numa rodada: nome do projeto (padrão: nome da pasta), idioma da UI (padrão: pt-BR), correções na tabela.
   7. Gerar `AGENTS.md`, `CLAUDE.md` (se não existir), `docs/specs/EXECUCAO.md` (se não existir) e `.claude/settings.json` com o marketplace e o plugin:
      ```json
      {
        "extraKnownMarketplaces": {
          "lodge": { "source": { "source": "github", "repo": "mreidt/lodge" } }
        },
        "enabledPlugins": { "lodge@lodge": true }
      }
      ```
      Conferir as chaves na documentação de settings do Claude Code. `settings.json` existente → mesclar com `jq`, preservando todas as chaves; JSON inválido → parar e reportar, sem tocar no arquivo.
   8. Não commitar. Terminar com a lista de arquivos criados ou alterados e as chaves `pendente`.

5. **`check.sh`**: todo `{{marcador}}` usado em `templates/*.tmpl` aparece documentado em `skills/lodge-repo/SKILL.md`. Remover `templates/.gitkeep`.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `skills/lodge-repo/SKILL.md` | **NOVO** |
| `templates/AGENTS.md.tmpl`, `templates/CLAUDE.md.tmpl`, `templates/EXECUCAO.md.tmpl` | **NOVO** |
| `templates/.gitkeep` | Removido |
| `scripts/check.sh` | Checagem dos marcadores |
| `docs/specs/EXECUCAO.md` | Registro do bloco |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Sobrescrever `AGENTS.md`, `CLAUDE.md` ou `settings.json` existente | Alta | Nunca sobrescrever; diff com confirmação; mescla de JSON preservando chaves; JSON inválido para tudo |
| Comando inventado no contrato | Média | Só scripts e alvos existentes; resto `pendente` |
| Chaves de `settings.json` diferentes da documentação | Média | Conferir a documentação; o Bloco 6 testa numa máquina sem o marketplace |

**Risco total do bloco**: Alto (escreve em arquivos existentes do usuário)

### Critérios de aceite

- [ ] Num diretório temporário fora do repositório, com `git init` e um `package.json` com `typecheck`, `lint` e `test`, a skill propõe esses três e marca as outras chaves como `pendente`.
- [ ] Com `AGENTS.md` existente, nada é escrito sem confirmação.
- [ ] Com `.claude/settings.json` existente contendo outras chaves, todas continuam lá depois da mescla.
- [ ] Com `.claude/settings.json` inválido, a skill para sem alterar o arquivo.
- [ ] As verificações acima estão descritas no `EXECUCAO.md`; `check.sh` sai com 0.

---

## BLOCO 5: lodge-repo — repositório vazio e perfis de stack

### Problema

Num repositório vazio não há o que detectar. A skill precisa ajudar a escolher a stack pelo objetivo do projeto, sem criar o tooling.

### Impacto hoje

O fluxo do Bloco 4 para no passo 3 quando não encontra manifesto.

### Estado atual do código

- `skills/lodge-repo/SKILL.md` (Bloco 4), passo 3, com o desvio "nenhum manifesto → fluxo de repositório vazio" ainda sem conteúdo.
- Formato de spec definido no `spec-generator` (Bloco 3).

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "feat(lodge-repo): suggest a stack for empty repositories"`.

1. **`skills/lodge-repo/stacks.md`** (arquivo auxiliar da skill), com perfil, stack padrão, alternativas e o motivo em uma linha:

   | Perfil | Padrão | Alternativas |
   |---|---|---|
   | Landing page / site de conteúdo | Astro + TypeScript + Tailwind, deploy estático | Next.js (se virar app), HTML + Vite (mínimo) |
   | SPA | React + Vite + TypeScript | — |
   | API HTTP | Fastify + TypeScript + Zod | FastAPI (Python) |
   | Worker / jobs | Node + TypeScript | Python |
   | CLI | TypeScript (Node) | Python (Typer), Rust |
   | Biblioteca | TypeScript | Python |

   A tabela é editável sem mexer no fluxo da skill.

2. **Fluxo de repositório vazio** no `SKILL.md`:
   1. Perguntar o que vai ser o projeto, em texto livre.
   2. Mapear para um perfil e propor a stack padrão com o motivo e as alternativas. Aceitar outra stack digitada. Objetivo que não bate com nenhum perfil → perguntar a stack diretamente.
   3. Gerar o `AGENTS.md` com a stack escolhida em `## Stack e estrutura` e **todas** as chaves do contrato como `pendente`.
   4. Gerar `docs/specs/01-scaffold.md` a partir de `templates/scaffold-spec.md.tmpl`. Já existe `docs/specs/01-*` → usar o próximo número livre. A spec tem o formato do `spec-generator`, `Status: Rascunho`, um bloco "Scaffold da stack <stack>" com passo 0 `chore: scaffold <stack> project`, e critérios de aceite: os comandos existem, `validate` sai com 0 e `## Comandos de validação` do `AGENTS.md` não tem mais `pendente`. Termina com uma nota para revisar com `/lodge:spec-hardener` antes de rodar.
   5. Não rodar nenhum gerador (`npm create`, `cargo init`, `uv init` etc.).

3. **`check.sh`**: a checagem de marcadores do Bloco 4 passa a cobrir `scaffold-spec.md.tmpl`.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `skills/lodge-repo/SKILL.md` | Fluxo de repositório vazio |
| `skills/lodge-repo/stacks.md` | **NOVO** |
| `templates/scaffold-spec.md.tmpl` | **NOVO** |
| `docs/specs/EXECUCAO.md` | Registro do bloco |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Spec de scaffold fora do formato do `run-spec` | Média | Template no formato do `spec-generator`; conferência registrada |
| Sobrescrever uma spec existente | Baixa | Próximo número livre em `docs/specs/` |
| Sugestão de stack inadequada | Baixa | Sempre com alternativas e confirmação |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] Num diretório vazio com `git init`, pedir "uma landing page" leva à sugestão Astro com motivo e alternativas.
- [ ] O `AGENTS.md` gerado tem as sete chaves como `pendente`.
- [ ] `docs/specs/01-scaffold.md` tem mapa de dependências, avaliação de risco com `**Risco total do bloco**`, critérios de aceite e passo 0 com a linha de commit.
- [ ] Nenhum gerador foi executado (o diretório só tem os arquivos da skill).
- [ ] Verificações descritas no `EXECUCAO.md`; `check.sh` sai com 0.

---

## ── Fase 3 ──

## BLOCO 6: README, instalação e teste de ponta a ponta

### Problema

Falta documentar como instalar, atualizar e migrar das cópias atuais, e falta provar que o plugin instalado funciona de verdade.

### Impacto hoje

Nada garante que os nomes com namespace, os manifestos e o `settings.json` gerado funcionam fora do clone de desenvolvimento.

### Estado atual do código

- Plugin completo depois dos Blocos 1 a 5, versão `0.1.0` em `.claude-plugin/plugin.json`.

### Solução proposta

0. Ao concluir o bloco, registrar a verificação em `docs/specs/EXECUCAO.md` e rodar `git add -A && git commit -m "docs: document lodge install, update and migration"`.

1. **`README.md`** (pt-BR): o que o Lodge traz; instalação pelo marketplace local (`/plugin marketplace add ~/workspace/lodge`) e pelo GitHub (`/plugin marketplace add mreidt/lodge`); `/plugin install lodge@lodge`; atualização; uso (`/lodge:lodge-repo`, `/lodge:spec-generator`, `/lodge:spec-hardener`, `/lodge:run-spec`, `/lodge:post-implementation-review`); o contrato de comandos com a tabela de presets por linguagem.
2. **Migração** (seção do README): depois de instalar o plugin, remover `~/.claude/skills/spec-generator`, `spec-hardener` e `post-implementation-review`. Repositórios com cópia local de `run-spec` e `spec-*` (o WatsonBrain) migram por uma spec própria naquele repositório.
3. **Teste de ponta a ponta**, registrado no `EXECUCAO.md`, num diretório temporário com `git init` e um projeto Node mínimo (`package.json` com `lint` e `test` triviais):
   - instalar o plugin pelo marketplace local;
   - rodar `/lodge:lodge-repo` e conferir os arquivos gerados;
   - rodar `/lodge:run-spec` numa spec de um bloco trivial até o implementador commitar e o revisor devolver o veredito, sem push nem PR (o diretório não tem remoto);
   - registrar o que funcionou e o que não.
4. `plugin.json` vai para `1.0.0` só se o teste de ponta a ponta passar; senão, o bloco fica bloqueado com o registro da falha.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `README.md` | **NOVO** |
| `.claude-plugin/plugin.json` | Versão `1.0.0` |
| `docs/specs/EXECUCAO.md` | Registro do bloco e do teste de ponta a ponta |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Plugin não carrega quando instalado de verdade | Média | Teste de ponta a ponta antes de `1.0.0` |
| `run-spec` tenta push num diretório sem remoto | Baixa | Teste para antes do `spec-pr-creator`; registrar o comportamento |

**Risco total do bloco**: Médio

### Critérios de aceite

- [ ] README cobre instalação local e pelo GitHub, atualização, uso das cinco skills e migração.
- [ ] Teste de ponta a ponta registrado: plugin instalado, `lodge-repo` gerou os arquivos e `run-spec` despachou implementador e revisor com namespace.
- [ ] `plugin.json` em `1.0.0` somente com o teste verde.
- [ ] `check.sh` sai com 0.

---

## Fora de escopo

- Migração do WatsonBrain para o plugin (apagar `.claude/skills/run-spec` e `.claude/agents/spec-*` e declarar o Lodge em `.claude/settings.json`): spec própria no WatsonBrain, depois do Bloco 6.
- Criação de tooling ou scaffold pela skill `lodge-repo`.
- Pin de versão do plugin por repositório.
- Agents globais que não são do fluxo de specs (`pr-reviewer`, `security-code-reviewer` etc.).
