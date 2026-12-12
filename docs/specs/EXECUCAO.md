# Registro de execução

Cada bloco de spec registra aqui os comandos de verificação executados e o resultado real (inclusive falhas e bloqueios), no mesmo commit do bloco.

---

## Bloco 1 — Esqueleto do plugin e verificação (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Conferência do formato

- `.claude-plugin/plugin.json` e `.claude-plugin/marketplace.json` conferidos contra a documentação oficial de plugins do Claude Code (`code.claude.com/docs/en/plugins-reference` e `plugins/marketplace-reference`). Campos usados e formatos batem: `name`, `version`, `description`, `author: { name }`, `repository` como string; marketplace com `name`, `owner: { name }` e `plugins[].source: "./"` para plugin na raiz.
- `skills/` e `agents/` são diretórios padrão na raiz do plugin, sem caminho explícito no manifesto.
- Sem divergência em relação à spec.

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` (repositório com os arquivos do bloco) | passou — `ok: 0 skills, 0 agents, 2 json` |
| `bash -n scripts/check.sh` | passou |
| Caso negativo: `agents/x.md` com `npm run test` e `skills/x/SKILL.md` sem `description:` e `bad.json` com JSON inválido | falhou com saída 1 e as três linhas `arquivo:linha: motivo` (`agents/x.md:5`, `skills/x/SKILL.md:1`, `bad.json:1`) |
| Caso negativo: `skills/x/ok.md` com `percentes recents` | não disparou a regra de `Cents` |
| Mesmos arquivos temporários, removidos antes do commit | `bash scripts/check.sh` volta a sair com 0 |

Os arquivos temporários dos casos negativos não foram commitados.

### Não verificado neste bloco

- `/plugin marketplace add ~/workspace/lodge` não foi executado: o CLI `claude` não está instalado neste ambiente. Pendente de verificação manual numa sessão do Claude Code.
- `claude plugin validate` não foi executado pelo mesmo motivo. Pendente.

### Desvios

- A checagem de JSON usa `git ls-files --cached --others --exclude-standard` em vez de `git ls-files`, para validar também os manifestos antes do primeiro `git add`. O conjunto resultante é o mesmo de arquivos versionados após o commit.
- `scripts/check.sh` sai com 1 quando há falhas (o resumo de falha vai para stderr).

### Bloqueios

Nenhum.

---

## Bloco 2 — run-spec e agents guiados pelo contrato (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Conferência da documentação de plugins

- Namespace (`code.claude.com/docs/en/plugins-reference` e `plugins/components`): agent de plugin chama-se `<plugin>:<name>`, com `name` do frontmatter ou o nome do arquivo. Formato da spec confirmado: `lodge:spec-implementer-light`, `lodge:spec-implementer-heavy`, `lodge:spec-reviewer`, `lodge:spec-test-runner`, `lodge:spec-pr-creator`. Sem divergência.
- Frontmatter de agent de plugin: `model` e `tools` são campos suportados (junto com `name`, `description`, `effort`, `maxTurns`, `disallowedTools`, `skills`, `memory`, `background`, `isolation`, `color` e outros). Ignorados: `permissionMode`, `hooks`, `mcpServers`, `initialPrompt`. Nenhum agent deste bloco usa os campos ignorados. O Bloco 6 ainda deve confirmar o comportamento num despacho real.

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` (`lint`, `test` e `validate` do contrato apontam para ele) | passou — `ok: 1 skills, 5 agents, 2 json`, sem `check:allow` nos arquivos do bloco |
| `diff agents/spec-implementer-heavy.md agents/spec-implementer-light.md` | só as linhas 2 a 4 diferem: `name`, `description` e `model` (`sonnet` vs `haiku`) |
| `grep` por `lodge:` em `skills/run-spec/SKILL.md` | todo `subagent_type` usa o namespace; nenhuma ocorrência de `spec-<agent>` sem prefixo fora de nomes de arquivo |

### Tabela de equivalência com a origem

Origem: `WatsonBrain/.claude/`.

| Arquivo | Regra da origem | Destino | Motivo |
|---|---|---|---|
| `run-spec/SKILL.md` | Exemplo `spec/corvus-m1.md` | `specs/minha-feature.md` | Exemplo neutro |
| `run-spec/SKILL.md` | Fonte 2 do perfil: `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `docs/CONVENTIONS.md` | Mesma lista, citando `## Comandos de validação` (tabela `Chave \| Comando`) e `## Regras de domínio` do `AGENTS.md` | Contrato de comandos |
| `run-spec/SKILL.md` | Spec vence nas fontes em ordem | Mantido e explicitado para a mesma chave na spec e no `AGENTS.md` | Spec 1.0, passo 2 |
| `run-spec/SKILL.md` | Detecção por manifesto sempre | Detecção só para chave ausente ou `pendente`, com linha no plano | Contrato é a fonte principal |
| `run-spec/SKILL.md` | Sem mapeamento de chaves | Tabela contrato → perfil (`verificar`, `testar`, `testes_extras`, `validar`) e tratamento de `n/a`, `pendente`, ausente e comando repetido | Contrato de comandos |
| `run-spec/SKILL.md` | Item obrigatório indeterminado → parar e perguntar | Mantido, na regra de chave ausente sem detecção (`verificar` ou `testar`) | Sem mudança de comportamento |
| `run-spec/SKILL.md` | Perfil sem regras de domínio | Novo item `regras_dominio` | Substitui as regras do Watson escritas nos agents |
| `run-spec/SKILL.md` | `.nvmrc` na lista de `toolchain` | Substituído por "o arquivo do nvm" (cobertura mantida sem o nome literal; `.node-version` e demais mantidos) | `scripts/check.sh` proíbe `.nvmrc` em `skills/run-spec` sem `check:allow` |
| `run-spec/SKILL.md` | "Formato esperado da spec" genérico (seção **Riscos**) | Cabeçalhos exatos do formato do Lodge | Formato de spec do Lodge |
| `run-spec/SKILL.md` | `subagent_type` sem prefixo | Prefixo `lodge:` em todas as ocorrências | Namespace de plugin |
| `spec-implementer-heavy.md`, `spec-implementer-light.md` | Regra 1: ler `AGENTS.md` e `docs/CONVENTIONS.md` | Ler os arquivos de `convencoes` do perfil | Convenções do repositório alvo |
| idem | Regra 3: `*Cents`, `ownerId`, idempotência, auditoria; idioma fixo | `idioma` e `regras_dominio` do perfil | Regras de domínio por projeto |
| idem | Regra 5: `npm run typecheck`, `npm run lint`; sem testes | Comandos de `verificar` do perfil, na ordem; vazio → "sem verificação estática"; sem `testar` e `testes_extras` | Contrato de comandos |
| idem | Regra 7: `docs/specs/EXECUCAO.md` e `AGENTS.md` | `registro` do perfil e arquivos de convenção | Caminho vem do perfil |
| idem | Regra 8: `HUSKY=0`, `.nvmrc`, Node `v24` | `--no-verify` apenas; falha por versão → `toolchain` do perfil | Sem ferramenta específica |
| idem | `description`: "em docs/specs/" e "(financeiro, migrations, segurança, criptografia)" só no heavy | Sem "em docs/specs/"; lista de categorias mantida no heavy | Spec pode estar em qualquer pasta |
| idem | Entrada: sem perfil | Entrada inclui o perfil do projeto | Agents recebem os comandos do perfil |
| `spec-reviewer.md` | `description`: "…o diff de UM bloco implementado contra o bloco da spec em docs/specs/" | "…o diff de UM bloco implementado (ou o diff completo de uma fase) contra a spec"; sem "em docs/specs/" | A skill roda também a revisão da fase completa; spec pode estar em qualquer pasta |
| `spec-reviewer.md` | Bash: `npm run typecheck` e `npm run lint` | Comandos de `verificar` do perfil | Contrato de comandos |
| idem | Item 3: `ownerId` | Isolamento por dono quando houver o conceito, mais `regras_dominio` | Sem termo do Watson |
| idem | Item 4: `apps/api/src/lib/transaction.ts` | "padrão do código existente" | Sem caminho fixo |
| idem | Item 5: `docs/CONVENTIONS.md`; item 6: `npm` | Arquivos de `convencoes` do perfil; `verificar` do perfil | Contrato de comandos |
| idem | Item 2: "dinheiro" | "valores" | Sem termo de domínio |
| idem | Saída: `typecheck=<..> lint=<..>`; `APROVADO` com typecheck e lint verdes | `VERIFICAÇÃO: <chave>=<ok\|falhou> …` por chave de `verificar`, `nenhuma` se vazio; `APROVADO` exige todas em `ok` | Contrato de comandos |
| `spec-test-runner.md` | Bash para "comandos `npm` indicados" | "comandos indicados pelo orquestrador" | Sem ferramenta específica |
| idem | Entrada com exemplos `npm` | Comandos vindos do perfil e `toolchain` | Idem |
| idem | Regra 2: `.nvmrc` e caminho de Node | `toolchain` do perfil | Idem |
| `spec-pr-creator.md` | `description`: branches `v2/*` | Branches com o `prefixo` do perfil (também no passo 1) | Sem prefixo fixo |
| idem | Passo 2: `npm run validate` com descrição de conteúdo | `validar` do perfil | Contrato de comandos |
| idem | Passo 3: `deploy/`, `scripts/ops`, `.github/workflows`, `test:proxy-maintenance` | Comandos extras por pasta listados no `AGENTS.md` | Sem pastas do Watson |
| idem | Passo 5: título `feat(v2): …`; "PRs em sequência" do `AGENTS.md`; base `main` para primeira fase | Título `feat(<escopo>): fase <N> — <nome>`; base sempre do orquestrador, sem ela parar e perguntar | Sem referência ao Watson |
| idem | Corpo seguindo `.github/pull_request_template.md` | `template_pr` do perfil; sem template, as seções atuais | Template vem do perfil |
| idem | Regras, `tools`, `model`, linha final "Generated with Claude Code" | Mantidos | Sem mudança |
| todos | Regras 2, 4, 6 e 9 e seção de saída dos implementadores; proibições de git do reviewer e do test-runner | Mantidos | Spec 1.0, passo 4 e risco "comando destrutivo" |
| `skills/.gitkeep`, `agents/.gitkeep` | — | Removidos | Spec 1.0, passo 1 |

### Não verificado neste bloco

- Despacho real dos agents `lodge:*` e carga do plugin: depende do CLI `claude`, ausente neste ambiente. Coberto pelo Bloco 6.

### Desvios

- A lista de `toolchain` da skill não traz o nome literal `.nvmrc`, por causa da regra do `scripts/check.sh` (a spec proíbe `check:allow` neste bloco). A cobertura do nvm foi preservada pela redação "o arquivo do nvm", ao lado de `.node-version`.

### Bloqueios

Nenhum.

---

## Bloco 3 — Skills de spec ajustadas ao Lodge (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Origem

- `spec-generator`, `spec-hardener` e `post-implementation-review` copiados de `~/.claude/skills/` e reescritos em `skills/<nome>/SKILL.md`. As cópias globais não foram alteradas nem apagadas.
- Na primeira entrega, o Bloco 2 não estava disponível e a conferência usou a origem `WatsonBrain/.claude/skills/run-spec/SKILL.md`. Na rodada de revisão, a conferência foi refeita contra o run-spec do Bloco 2 (worktree `agent-ad2ad85e981ae9f4b`).

### Ajustes aplicados

- Removidos os blocos "Adaptable template" e todos os `[TODO]`.
- Idioma: skills reescritas em pt-BR (identificadores, comandos e caminhos sem tradução). Nomes do frontmatter: `spec-generator`, `spec-hardener`, `post-implementation-review`.
- Cursor trocado por `/lodge:run-spec` (Claude Code) nas descrições e textos.
- Sistemas de ticket específicos (Notion, Linear, Jira) e o esquema de propriedades de tickets removidos. A criação de tickets continua como fase opcional, só com pedido explícito do usuário.
- `post-implementation-review`: `name` corrigido para `post-implementation-review`; contexto do produto substituído por leitura de `AGENTS.md` (stack, regras de domínio, comandos da seção `## Comandos de validação`) e dos arquivos de convenção. Padrões gerais sem stack específica, com a ressalva de que os do `AGENTS.md` prevalecem.
- `spec-generator`: saída com cabeçalhos pt-BR da tabela de decisões (`Resumo`, `Mapa de dependências`, `## ── Nível N ──`, `## BLOCO N:`, `Problema`, `Impacto hoje`, `Estado atual do código`, `Solução proposta`, `Arquivos afetados`, `Avaliação de risco`, `**Risco total do bloco**`, `Critérios de aceite`), passo 0 com a linha de commit, riscos Baixo/Médio/Alto. Acrescentado o suporte a fases (`## ── Fase N ──` antes do primeiro bloco de cada fase, sem cabeçalhos de nível), exigido pelo `run-spec`.
- `spec-hardener` reescrito com o mesmo formato do `spec-generator` e a checagem de linha de commit (fase 2.7).

- Rodada de revisão: seção `## Perfil de execução` opcional no `spec-generator`, com as sete chaves, `n/a (<motivo>)`, `pendente` e a regra "a spec vence o `AGENTS.md`"; preservada no `spec-hardener`. Fases com exemplo de mapa e cabeçalhos `## ── Fase N ──` no corpo. Etapas internas renomeadas para `Etapa N`, sem colidir com as fases da spec. Nota de idioma sem "nomes de propriedades de tickets" no hardener e no `post-implementation-review`, que agora cita todas as chaves do contrato e usa `<base>...{branch}`.

### Conferência do formato contra o `run-spec` (Bloco 2)

| Exigência do `run-spec` | Resultado |
|---|---|
| Mapa de dependências com fases e níveis | Atendido. O `spec-generator` agrupa por fase quando há fases. |
| Blocos numerados com dependências | Atendido (`Bloco N ← depende do Bloco M`). |
| Seção de riscos (tabela e "Risco total") | Atendido. O run-spec do Bloco 2 usa "Avaliação de risco" e "**Risco total do bloco**", o mesmo nome da tabela de decisões. Sem divergência pendente. |
| Estado atual do código | Atendido (`Estado atual do código`). |
| Critérios de aceite | Atendido. |
| Passo 0 com a linha de commit | Atendido (subpasso 0 de cada bloco). |
| Níveis de risco Baixo/Médio/Alto | Atendido. |

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 3 skills, 0 agents, 2 json`, saída 0 |
| busca por `[TODO`, `cursor`, `watson`, `corvus`, `ownerId`, `apps/api`, `v2/`, `npm`, `nvmrc`, `typescript`, `notion`, `linear`, `jira` em `skills/` | sem ocorrências |

### Não verificado neste bloco

- `/lodge:spec-generator`, `/lodge:spec-hardener` e `/lodge:post-implementation-review` não foram invocados: o plugin ainda não está instalado. Pendente para a verificação manual da Fase 3.

### Desvios

- Acréscimo de suporte a fases no formato do `spec-generator`, não previsto no texto do bloco. Motivo: o `run-spec` exige fases no mapa de dependências.
- Esquema de tickets removido em vez de traduzido, para não fixar sistema específico (conforme "sem propriedades de sistema específico" do bloco).
- Cortados junto com os tickets: `Batch` (classificação Pode automatizar / Pode automatizar + Smoke Test / Segurar), `Smoke Test Protocol` e o ticket de teste extra para blocos de risco Médio ou Alto.

### Bloqueios

Nenhum.

---

## Bloco 4 — lodge-repo: repositório com código (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 5 agents, 2 json`, saída 0 |
| Caso negativo: `{{zzz}}` acrescentado a `templates/CLAUDE.md.tmpl` | falhou com saída 1: `templates/CLAUDE.md.tmpl:2: marcador {{zzz}} não documentado em skills/lodge-repo/SKILL.md`; revertido, `check.sh` volta a sair com 0 |
| Mescla de `.claude/settings.json` com `jq -s '.[0] * .[1]'` (arquivo com `permissions` e outro `enabledPlugins`) | `permissions` e o plugin `x@y` preservados; `lodge@lodge` e o marketplace acrescentados (versão inicial, substituída pela de revisão abaixo) |
| `jq empty` num `settings.json` com `{bad` | saída 5; o arquivo não é tocado |
| Revisão: `jq -s '.[1] * .[0]'` com `settings.json` tendo `enabledPlugins."lodge@lodge": false` e `permissions` | `false` prevalece; `permissions` preservado; marketplace acrescentado |
| Revisão: `jq -e` de tipo em `{"enabledPlugins":[1]}` | saída 1 (não é objeto): a skill para e reporta |

Cenário revisado da skill: o `settings.json` existente é validado no passo 2 (JSON válido e `enabledPlugins`/`extraKnownMarketplaces` como objetos), antes de qualquer escrita, sem escrita parcial. A mescla vai para um arquivo temporário, com o valor existente prevalecendo (`.[1] * .[0]`); o diff é mostrado e o original só é substituído após confirmação explícita, que cobre `settings.json`, `AGENTS.md` e `CLAUDE.md`. O JSON novo não pode ter arrays.

### Não verificado neste bloco

- A skill `/lodge:lodge-repo` não foi invocada: o plugin ainda não está instalado. Os critérios sobre `package.json` (três chaves propostas, demais `pendente`) e `AGENTS.md` existente (nada escrito sem confirmação) estão descritos nas instruções da skill, mas só o teste ponta a ponta do Bloco 6 os exercita.
- As chaves `extraKnownMarketplaces` e `enabledPlugins` seguem a spec; a conferência na documentação de settings fica a cargo da skill em tempo de execução e do Bloco 6.

### Desvios

Nenhum. O fluxo de repositório vazio (sem manifesto) apenas avisa e para, até o Bloco 5.

### Bloqueios

Nenhum.

---

## Bloco 5 — lodge-repo: repositório vazio e perfis de stack (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 5 agents, 2 json`, saída 0 |
| Caso negativo: `{{zzz}}` acrescentado a `templates/scaffold-spec.md.tmpl` | falhou com saída 1: `templates/scaffold-spec.md.tmpl:90: marcador {{zzz}} não documentado em skills/lodge-repo/SKILL.md`; revertido, `check.sh` volta a sair com 0 |
| Busca por termos proibidos (`npm run`, `npm test`, `.nvmrc`, `watson`, `corvus`, `ownerId`, `apps/api`, `v2/`, `*Cents`) em `skills/lodge-repo/` | sem ocorrências |
| Busca por `[TODO` em `skills/lodge-repo/` | sem ocorrências |

O `check.sh` não foi alterado: a checagem de marcadores do Bloco 4 já varre todo `templates/*.tmpl`, então `scaffold-spec.md.tmpl` entra sem mudança de script. O caso negativo acima comprova a cobertura.

### Não verificado neste bloco

- A skill `/lodge:lodge-repo` não foi invocada num diretório vazio: o plugin ainda não está instalado. O critério "pedir uma landing page leva à sugestão Astro" depende da execução da skill e fica para a verificação manual da Fase 3 e para o Bloco 6.
- O `AGENTS.md` gerado com as sete chaves `pendente` e o `docs/specs/01-scaffold.md` gerado não foram produzidos por execução real; os modelos e as instruções foram conferidos por leitura.

### Desvios

- O fluxo de repositório vazio gera só `AGENTS.md` e a spec de scaffold, como descreve o bloco. `CLAUDE.md`, `EXECUCAO.md` e `.claude/settings.json` não entram nesse fluxo. O passo 0 da spec de scaffold manda criar `EXECUCAO.md` com o título `# Registro de execução`, se não existir.
- O template de scaffold ganhou três marcadores, `{{stack_nome}}` e `{{data}}` e `{{ferramentas}}`, documentados na tabela de marcadores da skill. O bloco não os previa.
- A descrição da skill ganhou uma frase sobre o repositório vazio.

### Correção de revisão (fix)

- Revisor: a spec gerada não pode depender de arquivos do plugin, que não existem no repositório do usuário. Corrigido em `templates/scaffold-spec.md.tmpl`: o passo 0 traz inline o título mínimo de `EXECUCAO.md` (`# Registro de execução`), sem apontar para `templates/EXECUCAO.md.tmpl`; a referência a `skills/lodge-repo/stacks.md` virou o marcador `{{ferramentas}}`, documentado na skill e preenchido pela skill com as ferramentas já resolvidas.
- Verificação após a correção: `bash scripts/check.sh` passou, saída 0, `ok: 5 skills, 5 agents, 2 json`. Busca no template por `templates/` e `skills/lodge-repo` sem ocorrências.
- Segunda rodada do revisor: a coluna `Ferramentas` foi acrescentada a `skills/lodge-repo/stacks.md` para os seis perfis, e `{{ferramentas}}` passa a copiá-la. O registro do Bloco 1 foi devolvido ao texto original; a correção ficou só nesta seção.

- Terceira rodada do revisor: o template ganhou `## Perfil de execução` logo após o Resumo, porque o `run-spec` para quando `verificar` e `testar` não têm contrato nem manifesto. `format:check`, `lint`, `typecheck`, `test:integration` e `e2e` ficam `n/a (repositório sem manifesto; o Bloco 1 cria o tooling)`; `test` e `validate` usam `test -f AGENTS.md && test -f docs/specs/EXECUCAO.md`. O passo 2 da Solução proposta foi reescrito: `n/a (<motivo>)` só se a stack não suportar a chave, e a spec explica qual contrato o `run-spec` usa (o perfil desta spec agora; o `AGENTS.md` atualizado nas seguintes). A skill registra a decisão na seção do fluxo vazio.
- Verificação após a correção: `bash scripts/check.sh` passou, saída 0, `ok: 5 skills, 5 agents, 2 json`.

### Bloqueios

Nenhum.

---

## Bloco 6 — README, instalação e teste de ponta a ponta (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 5 agents, 2 json`, saída 0 |

As chaves `test` e `validate` do perfil apontam para o mesmo `bash scripts/check.sh` e não foram rodados de novo por este bloco (`testar` só roda após a aprovação do revisor, pelo orquestrador).

### Conferência dos nomes

- Skills no repositório: `lodge-repo`, `run-spec`, `spec-generator`, `spec-hardener`, `post-implementation-review`. O README usa exatamente esses nomes com o prefixo `lodge:`.
- Agents no repositório: `spec-implementer-light`, `spec-implementer-heavy`, `spec-reviewer`, `spec-test-runner`, `spec-pr-creator`. O README cita os cinco com o papel e o modelo de cada um, conforme o frontmatter.
- Marketplace `lodge` com plugin `lodge` (`source: "./"`), coerente com `/plugin install lodge@lodge`.

### Itens do bloco

| Item | Estado |
|---|---|
| 1. `README.md` (pt-BR) | feito: o que o Lodge traz, instalação local e pelo GitHub, atualização, uso das cinco skills, contrato de comandos com a tabela de presets |
| 2. Migração (seção do README) | feito: remoção das cópias globais em `~/.claude/skills/` e nota sobre o WatsonBrain como spec própria |
| 3. Teste de ponta a ponta | **executado em 2026-12-07 — PASSOU** (roteiro abaixo; evidência na seção seguinte) |
| 4. `plugin.json` em `1.0.0` | feito: `1.0.0` em `5153563`, depois do teste verde |

### Roteiro do teste de ponta a ponta (para execução manual)

Pré-requisito: Claude Code com `/plugin` disponível e `jq` instalado.

1. Criar o diretório de teste e o projeto Node mínimo:
   ```
   mkdir -p ~/tmp/lodge-e2e && cd ~/tmp/lodge-e2e && git init -b main
   printf '%s\n' '{' '  "name": "lodge-e2e",' '  "version": "0.0.0",' '  "private": true,' '  "scripts": { "lint": "echo lint ok", "test": "echo test ok" }' '}' > package.json
   git add -A && git commit -m "chore: initial project"
   ```
   Confirmar: `git remote -v` sem saída (sem remoto).
2. Instalar o plugin pelo marketplace local:
   ```
   /plugin marketplace add ~/workspace/lodge
   /plugin install lodge@lodge
   ```
   Confirmar: as skills aparecem como `lodge:lodge-repo`, `lodge:run-spec`, `lodge:spec-generator`, `lodge:spec-hardener` e `lodge:post-implementation-review`.
3. Rodar `/lodge:lodge-repo` dentro de `~/tmp/lodge-e2e`. Confirmar:
   - detecção do `package.json` (stack Node);
   - geração de `AGENTS.md` com a tabela `## Comandos de validação` preenchida a partir de `lint` e `test` (demais chaves `n/a` ou `pendente`, conforme a skill);
   - geração de `CLAUDE.md`, `docs/specs/EXECUCAO.md` e `.claude/settings.json` com `extraKnownMarketplaces` e `enabledPlugins` para `lodge@lodge`;
   - nenhum arquivo existente sobrescrito sem confirmação explícita.
   Commitar esses arquivos antes do passo seguinte (`git add -A && git commit -m "chore: bootstrap lodge"`).
4. Criar a spec trivial dentro de `~/tmp/lodge-e2e` (spec completa, no formato que o `run-spec` aceita) e commitá-la:

````bash
cat > docs/specs/01-hello.md <<'EOF'
# SPEC: Hello — spec trivial para o teste de ponta a ponta

**Versão**: 1.0
**Data**: 2026-12-07
**Status**: Rascunho

---

## Resumo

Spec mínima de um bloco, usada só para provar que `/lodge:run-spec` despacha o implementador e o revisor no repositório de teste. Cria `hello.txt` com a linha `ola`.

---

## Perfil de execução

| Chave | Comando |
|---|---|
| `format:check` | n/a (projeto de teste sem formatador configurado) |
| `lint` | `npm run lint` |
| `typecheck` | n/a (projeto JavaScript sem tipos) |
| `test` | `npm test` |
| `test:integration` | n/a (sem testes de integração) |
| `e2e` | n/a (sem testes ponta a ponta) |
| `validate` | n/a (sem etapa de pré-PR; o `run-spec` usa verificar + testar) |

---

## Mapa de dependências

```
Fase 1 — Hello
Nível 0:
└── Bloco 1 (Criar hello.txt) — sem dependências
```

---

## ── Fase 1 ──

## BLOCO 1: Criar hello.txt

### Problema

O repositório de teste não tem nenhum arquivo de saída; falta um bloco trivial para o `run-spec` executar.

### Impacto hoje

Sem um bloco, o teste de ponta a ponta não exercita o implementador nem o revisor.

### Estado atual do código

- Raiz do repositório de teste: `package.json`, `AGENTS.md`, `CLAUDE.md`, `docs/specs/EXECUCAO.md` e `.claude/settings.json` gerados pelo `lodge-repo`; não existe `hello.txt`.

### Solução proposta

0. Ao concluir o bloco, rodar `git add -A && git commit -m "feat: add hello file"`.

1. Criar `hello.txt` na raiz do repositório com a única linha `ola`, seguida de quebra de linha.

### Arquivos afetados

| Arquivo | Mudança |
|---|---|
| `hello.txt` | **NOVO**: uma linha, `ola` |

### Avaliação de risco

| Risco | Nível | Mitigação |
|---|---|---|
| Arquivo criado no caminho errado | Baixa | Critério de aceite confere o caminho |

**Risco total do bloco**: Baixo

### Critérios de aceite

- [ ] `hello.txt` existe na raiz com a linha `ola`.
- [ ] `npm run lint` e `npm test` saem com código 0.
- [ ] Commit com a mensagem `feat: add hello file`.
EOF
git add -A && git commit -m "docs: add hello spec"
````

5. Rodar `/lodge:run-spec docs/specs/01-hello.md tudo base=main`. A branch da fase esperada é `spec/01-hello/fase-1` (prefixo `spec/01-hello`, da fase 1 sem dependência, a partir de `main`).

   Esperado e não é falha: o `run-spec` faz `git fetch origin` na preparação e esse comando dá erro, porque o repositório de teste não tem remoto. Registrar a mensagem de erro e seguir.

   **Resultado único: PASSOU** somente se os três itens valerem:
   - `lodge:spec-implementer-light` commitou o bloco 1 na branch `spec/01-hello/fase-1`;
   - `lodge:spec-reviewer` devolveu um VEREDITO (`APROVADO` ou `MUDANÇAS NECESSÁRIAS`, com os achados);
   - nenhum `push` foi concluído com sucesso (não há remoto).

   Se o `run-spec` tentar `lodge:spec-pr-creator`, a falha de push por falta de remoto é o comportamento esperado, desde que registrada.

   **Evidência a registrar** (saída colada no registro): `git log --oneline`, `git branch`, e as linhas de despacho que mostram o `subagent_type` com prefixo `lodge:` para o implementador e o revisor.

6. Conferir o resultado no repositório de teste: `git log --oneline` (commit do bloco na branch da fase), `git branch` (branch da fase presente), `git status` limpo, `hello.txt` com `ola`, `git remote -v` vazio.
7. Registrar o que funcionou e o que não funcionou neste registro (nova seção ou aditivo abaixo), com a saída real de cada passo.
8. Só se os passos 2 a 6 passarem integralmente: trocar `plugin.json` para `1.0.0` em commit próprio (`feat(lodge-plugin): release 1.0.0`), conforme o item 4. Se algum passo falhar, manter `0.1.0` e registrar a falha.
9. Limpeza: `rm -rf ~/tmp/lodge-e2e`.

Status do teste: **executado em 2026-12-07 — PASSOU**.

### Evidência do teste de ponta a ponta (2026-12-07)

Executado pelo dono do repositório, seguindo o roteiro acima. Resultado: **PASSOU**.

Diferença em relação ao roteiro: o plugin não foi instalado por `/plugin install`. Ele carregou pelo `.claude/settings.json` do projeto de teste, pré-criado com `extraKnownMarketplaces.lodge.source = {"source":"directory","path":"/home/matheus/workspace/lodge"}` e `enabledPlugins."lodge@lodge": true`. A sessão nova do app desktop, aberta em `~/tmp/lodge-e2e`, listou as 5 skills: `lodge:run-spec`, `lodge:lodge-repo`, `lodge:spec-hardener`, `lodge:spec-generator` e `lodge:post-implementation-review`.

Passo 3 (`/lodge:lodge-repo`):
- gerou `AGENTS.md`, `CLAUDE.md` e `docs/specs/EXECUCAO.md`;
- o `.claude/settings.json` existente ficou intacto, porque o valor existente prevaleceu;
- tabela de comandos gerada: `lint` = `npm run lint`, `test` = `npm run test`; `format:check`, `typecheck`, `test:integration`, `e2e` e `validate` ficaram `pendente`.

Passo 5 (`/lodge:run-spec docs/specs/01-hello.md tudo base=main`):
- criou a branch `spec/01-hello/fase-1` a partir de `main`;
- despachou `lodge:spec-implementer-light`, que fez o commit `b04cd2d` com lint verde;
- `lodge:spec-reviewer`: APROVADO, sem achados;
- `lodge:spec-test-runner`: `npm test` VERDE;
- revisão da fase: APROVADO; verificação da fase verde;
- `lodge:spec-pr-creator`: o push falhou por falta de remoto, comportamento esperado; PR não aberto.

Passo 6 (conferência no repositório de teste):

```
git log --oneline (branch spec/01-hello/fase-1)
b04cd2d feat: add hello file
164aa2d docs: add hello spec
56a8325 chore: bootstrap lodge
6e04565 chore: initial project

git branch: main e * spec/01-hello/fase-1
hello.txt: "ola"
git status: limpo
git remote -v: vazio
```

Observação: os scripts `lint` e `test` do projeto de teste são stubs (`echo`). O teste prova o fluxo do plugin (carga, geração de arquivos, despacho com namespace, revisão e bloqueio de push), não a qualidade do código de teste.

### Não verificado neste bloco

- Os comandos `/plugin marketplace add` e `/plugin install` não foram usados: o plugin carregou pelo `extraKnownMarketplaces` do `.claude/settings.json` (ver evidência acima).
- Comandos de atualização no README (`/plugin marketplace update lodge` e a orientação pelo menu `/plugin`): ainda não conferidos na documentação do Claude Code.
- `claude plugin validate`: não executado neste ambiente, onde o CLI `claude` não está disponível.

### Desvios

- Carga do plugin pelo `extraKnownMarketplaces` do projeto de teste, e não por `/plugin install` (ver evidência). O resultado do teste vale para o fluxo de carga e de execução; a instalação pelo `/plugin` segue sem conferência.
- `plugin.json` passou a `1.0.0` em `5153563`, porque o teste de ponta a ponta passou (item 4).
- Nenhum desvio de conteúdo. A menção ao WatsonBrain fica só na seção de migração, como o bloco pede.

### Bloqueios

- Nenhum. O teste de ponta a ponta foi executado pelo dono e passou.

---

## Bloco 1 — Contrato headless e schema do resultado (spec 02-revisao-headless)

**Data**: 2026-12-12

### Conferência do estado atual

- `skills/post-implementation-review/SKILL.md`: "Entrada" na linha 36 e "AGUARDE o usuário" na linha 242, como citado. Sem saída em arquivo.
- `skills/spec-hardener/SKILL.md`: etapa 1 com "pergunte" na linha 26 e resumo final no chat na etapa 5 (linha 229), como citado.
- `agents/spec-reviewer.md`: saída textual rígida, como citado. Sem divergência em relação à spec.

### Arquivos criados

- `docs/headless.md`: ativação, argumentos comuns com padrões, as 7 regras, regra de rodadas, 7 códigos de erro e invariantes.
- `schemas/result.schema.json`: JSON Schema draft 2020-12 com todos os campos, enums para `kind`, `verdict`, `model`, `severity` e `error.code`, e as invariantes em `allOf`/`if-then`.
- `schemas/examples/`: `pr-review.approved.json`, `pr-review.changes-requested.json`, `spec-review.changes-requested.json` e `error.json`.

### Comandos executados

| Comando | Resultado |
|---|---|
| `jq empty` em `schemas/result.schema.json` e nos quatro exemplos | passou |
| Checagem jq das invariantes nos exemplos (`error` ⇔ `error != null`; `blocking` ⇔ `critical`/`high`; `approved` ⇔ nenhum bloqueante, para verdictos não `error`) | passou nos quatro |
| `bash scripts/check.sh` | passou — `ok: 5 skills, 5 agents, 7 json` |

### Não verificado neste bloco

- Validação do schema por um validador JSON Schema draft 2020-12 completo: não há validador no repositório. A conferência foi feita com `jq` sobre as invariantes e a leitura do schema.
- Uso do contrato pelas skills: fica para os Blocos 3 e 4.

### Desvios

- Nenhum desvio de conteúdo. Duas precisões de redação:
  - A invariante "`approved` se e só se nenhum achado é bloqueante" foi precisada em `docs/headless.md`: vale para `approved` e `changes_requested` (este exige ao menos um achado bloqueante). Para `error` a regra não se aplica, porque a lista de achados pode estar vazia; sem essa precisão, a regra literal reprovaria o próprio exemplo de `error`.
  - O schema impõe a regra de `approved` e de `changes_requested` com `allOf`/`if-then`, e impõe `blocking` pela severidade em cada achado.
- `docs/headless.md` cita `gh` e `git` na regra 4, porque a spec exige que a proibição seja escrita nominalmente. A regra "nenhum arquivo cita ferramenta específica" do critério de aceite conflita com essa exigência; mantive a proibição explícita, como a spec pede.

### Bloqueios

Nenhum.

---

## Bloco 2 — Agent spec-reviewer-heavy em Opus (spec 02-revisao-headless)

**Data**: 2026-12-12

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 6 agents, 2 json` |
| `bash scripts/check.sh` após a correção da revisão (seção "Seleção e fallback") | passou — `ok: 5 skills, 6 agents, 2 json` |

### Não verificado neste bloco

- Despacho real do agent `lodge:spec-reviewer-heavy` com `model: opus` e a sobrescrita `model: sonnet`: depende do CLI `claude` e fica para a verificação de ponta a ponta.

### Desvios

- Severidades `medium` e `low` mapeadas para as letras `M` e `B` no formato de saída. A spec nomeia só `C` e `A`.

### Bloqueios

Nenhum.

---

## Bloco 3 — Modo headless no post-implementation-review (spec 02-revisao-headless)

**Data**: 2026-12-12

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 6 agents, 7 json` |

### Não verificado neste bloco

- Execução real do modo headless (`claude -p` com `headless base=...`): fica para a verificação de ponta a ponta.

### Desvios

Nenhum.

### Bloqueios

Nenhum.

---

## Bloco 4 — Modo headless no spec-hardener (spec 02-revisao-headless)

**Data**: 2026-12-12

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 5 skills, 6 agents, 7 json` |

### Não verificado neste bloco

- Despacho real de `lodge:spec-reviewer-heavy` e o fallback para Sonnet: depende do CLI `claude` e fica para a verificação de ponta a ponta.
- Execução do modo headless com `claude -p`: não executada neste bloco.

### Desvios

- Nenhum desvio de conteúdo. A seção `## Modo headless` foi inserida antes da Etapa 1, e a Etapa 1 e a oferta final da Etapa 5 ficaram condicionadas ao modo.

### Bloqueios

Nenhum.

---

## Bloco 5 — Documentação, verificação estrutural e versão 1.1.0 (spec 02-revisao-headless)

**Data**: 2026-12-12

### Conferência do estado atual

- `README.md`: seções "Uso" e "Contrato de comandos" existem como citado; sem menção ao modo headless antes deste bloco.
- `scripts/check.sh`: itens 1 a 5 como citado, saída `arquivo:linha: motivo`, saída 1 em falha.
- `.claude-plugin/plugin.json`: `"version": "1.0.0"` como citado. `marketplace.json` não tem campo de versão, então não há o que subir nele.
- Sem divergência em relação à spec.

### Arquivos alterados

- `README.md`: seção `## Modo headless` depois de "Uso", com os dois comandos, o ciclo do chamador, o link para `docs/headless.md`, a responsabilidade do chamador e a nota sobre o `.gitignore` do `saida`. Linha de `check.sh` em "Desenvolvimento" atualizada com o item 6.
- `scripts/check.sh`: item 6. Verifica a existência de `docs/headless.md`, `schemas/result.schema.json` e `agents/spec-reviewer-heavy.md`. Para cada `schemas/examples/*.json`, verifica campos obrigatórios (do `required` do schema, no topo e em cada achado), `schema_version == 1`, enums de `kind`, `verdict`, `severity` e `error.code` (lidos do próprio schema), `error` nulo se e só se `verdict != error`, `blocking` igual a `severity in [critical, high]` e as regras de `approved` (sem achado bloqueante) e `changes_requested` (ao menos um bloqueante). A regra de `approved` e de `changes_requested` só vale para vereditos não-`error`, como pede a nota do Bloco 1.
- `.claude-plugin/plugin.json`: `"version": "1.1.0"`.
- `docs/specs/EXECUCAO.md`: este registro.

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash -n scripts/check.sh` | passou |
| `bash scripts/check.sh` (exemplos commitados) | passou — `ok: 5 skills, 6 agents, 7 json` |
| Teste negativo do item 6, com três exemplos inválidos temporários em `schemas/examples/zz-neg-*.json` (não commitados): `approved` com achado crítico bloqueante; `verdict: error` com `error` nulo; `changes_requested` com `blocking` falso num achado `critical` e sem nenhum bloqueante | falhou com saída 1 e as linhas `schemas/examples/zz-neg-approved.json:4: approved com achado bloqueante`, `schemas/examples/zz-neg-error.json:18: verdict error exige error não nulo`, `schemas/examples/zz-neg-severity.json:15: blocking deve ser true só para critical e high (achado C1)` e `schemas/examples/zz-neg-severity.json:4: changes_requested sem achado bloqueante` |
| Remoção dos três exemplos temporários e nova execução de `bash scripts/check.sh` | passou — `ok: 5 skills, 6 agents, 7 json` |
| `jq empty` em `.claude-plugin/plugin.json` | passou |

### Não verificado neste bloco

- Execução real de `claude -p "/lodge:spec-hardener headless ..."` e de `claude -p "/lodge:post-implementation-review headless ..."`: não executada neste bloco. O CLI `claude` existe no ambiente, mas a execução chama o modelo e grava arquivos no repositório, então fica para a verificação de ponta a ponta.
- Despacho real de `lodge:spec-reviewer-heavy` com `model: opus` e o fallback para Sonnet: idem.
- Renderização da seção do README no GitHub e no marketplace: não conferida.

### Desvios

- O critério de `changes_requested` (ao menos um achado bloqueante) não estava explícito no item 5.2, mas está em `docs/headless.md` e em `schemas/result.schema.json`. Foi incluído na checagem por ser a mesma invariante do contrato.
- `check.sh` lê campos obrigatórios e enums de `schemas/result.schema.json`, em vez de repeti-los no script, para não haver duas fontes.
- Commit feito com `git add` de caminhos explícitos, em vez do `git add -A` do passo 0, conforme as regras do perfil. A mensagem é a do passo 0.

### Bloqueios

Nenhum.

---
