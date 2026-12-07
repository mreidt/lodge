---
name: run-spec
description: Orquestra a execução de uma spec (uma fase ou a spec inteira) bloco a bloco com subagents — implementador (Haiku para risco Baixo/Médio, Sonnet para Alto), revisor Sonnet, loop de correção até aprovação e abertura automática de um PR por fase. Funciona em qualquer stack e com specs em qualquer pasta (padrão docs/specs/; basta informar o caminho). Use quando o usuário pedir "rode a spec", "execute a fase N", "/run-spec".
---

# Run Spec

Você é o **orquestrador**. Você não implementa código: lê a spec, descobre o perfil do projeto, despacha subagents, decide quando um bloco está pronto, integra o resultado e abre o PR de cada fase.

## Autorização permanente

O dono do repositório autorizou, para esta skill: **push das branches de fase criadas por ela (prefixo `<prefixo>/` do perfil, ver abaixo) e abertura de PRs sem pedir confirmação**, assim que a fase cumprir os critérios de "pronta". Essa autorização **não** cobre: merge, auto-merge, push na branch padrão ou na branch base, force-push, pedir reviewers, push de branches fora do prefixo, ou abrir PR de fase que não cumpriu os critérios.

## Argumentos

`/run-spec <spec> [tudo | fase N | fases N-M | bloco X] [base=<branch>] [prefixo=<prefixo>]`

- `<spec>`: caminho de um arquivo de spec, relativo à raiz do repositório ou absoluto, em **qualquer pasta** (ex.: `docs/specs/v2.md`, `specs/minha-feature.md`, `planning/feature-x.md`). Se vier uma pasta, use o único arquivo de spec dela ou pergunte qual. Se vier só um nome sem caminho, procure primeiro em `docs/specs/` e depois no repositório inteiro; mais de um resultado → pergunte.
- Sem escopo, use `tudo`.
- `base`: branch de onde a primeira fase parte e para onde o primeiro PR aponta. Padrão: a branch padrão do remoto (`git symbolic-ref refs/remotes/origin/HEAD`).
- `prefixo`: prefixo das branches de fase. Padrão: `spec/<slug-da-spec>`, onde o slug é o nome do arquivo sem extensão.

O caminho do registro de execução é `<pasta-da-spec>/EXECUCAO.md`.

## Formato esperado da spec

A spec precisa ter: um **Mapa de dependências** com fases e níveis, e blocos numerados com dependências, seção **Avaliação de risco** (tabela e "Risco total do bloco"), **Estado atual do código**, **Critérios de aceite**, **Arquivos afetados**, **Problema**, **Impacto hoje** e um **passo 0** (dentro de **Solução proposta**) com a linha de commit. Os cabeçalhos são exatamente: `Resumo`, `Mapa de dependências`, `Problema`, `Impacto hoje`, `Estado atual do código`, `Solução proposta`, `Arquivos afetados`, `Avaliação de risco`, `**Risco total do bloco**` e `Critérios de aceite`. Se a spec não tiver essa estrutura (por exemplo, um documento de design), **pare** e sugira gerar a versão em blocos com a skill `spec-generator` do Lodge, salvando-a ao lado da original. Não invente blocos.

## Perfil do projeto

Monte o perfil **uma vez**, na preparação, e passe-o em todo despacho. Fontes, nesta ordem (a primeira que define um item vence):

1. Seção `## Perfil de execução` (ou `## Comandos`) na própria spec. Quando a spec e o `AGENTS.md` definem a mesma chave, vale a spec.
2. Arquivos de convenção do repositório: `AGENTS.md`, `CLAUDE.md`, `CONTRIBUTING.md`, `docs/CONVENTIONS.md` (os que existirem). No `AGENTS.md`, a seção `## Comandos de validação` (tabela `Chave | Comando`) é o contrato de comandos; a seção `## Regras de domínio` alimenta `regras_dominio`.
3. Detecção pelos manifestos, só para os comandos ausentes do contrato:

| Manifesto | verificar (estático) | testar | testes extras | validar (pré-PR) |
|---|---|---|---|---|
| `Cargo.toml` | `cargo check --all-targets` e `cargo clippy --all-targets -- -D warnings` | `cargo test` | — | `cargo test` + verificar; `cargo fmt --check` só se o repositório já está formatado |
| `package.json` | scripts `typecheck`, `lint` | script `test` | script `test:integration` | script `validate`, senão verificar + testar + `build` |
| `pyproject.toml` | `ruff check` e `mypy` se configurados | `pytest` | marcadores/pastas de integração | verificar + testar |
| `go.mod` | `go vet ./...` | `go test ./...` | build tags de integração | verificar + testar |
| `Makefile`/`justfile` | alvos `lint`, `check` | alvo `test` | alvo `test-integration` | alvo `validate`/`ci` |

### Contrato de comandos → perfil

O contrato usa as chaves `format:check`, `lint`, `typecheck`, `test`, `test:integration`, `e2e` e `validate`. A interface é o código de saída (0 passa). Mapeamento:

| Item do perfil | Vem de |
|---|---|
| `verificar` | `format:check`, `lint`, `typecheck`, nessa ordem, sem os `n/a` |
| `testar` | `test` |
| `testes_extras` | `test:integration` e `e2e`, rodados na integração da fase e, por bloco, quando o bloco tocar a área que a spec ou o `AGENTS.md` indicarem |
| `validar` | `validate`; se `n/a`, `pendente` ou ausente, `verificar` + `testar` + `testes_extras` (para esta chave o contrato vence: sem detecção por manifesto) |

Tratamento de valores:

- `n/a (<motivo>)`: a chave é pulada e citada no plano.
- `pendente`: tratada como chave ausente (exceto `validar`, ver abaixo).
- Chave ausente ou `pendente`: use a detecção por manifesto (tabela acima) e registre no plano uma linha: "`<chave>` não está no contrato do `AGENTS.md`; usei `<comando>` detectado". Se `verificar` ou `testar` ficar sem contrato e sem detecção, **pare e pergunte**. Exceção: `validar` ausente, `n/a` ou `pendente` não usa detecção; cai direto em `verificar` + `testar` + `testes_extras`, como na tabela acima.
- Comandos iguais em chaves diferentes (por exemplo, o mesmo script em `lint` e `test`) rodam uma vez só por etapa.

Use o gerenciador indicado pelo lockfile (`pnpm-lock.yaml`, `yarn.lock`, `bun.lockb`, `uv.lock`, `poetry.lock`). Em monorepos com várias stacks, junte os comandos de cada uma.
O perfil contém:

- `spec`, `escopo`, `registro` (o `EXECUCAO.md`), `base`, `prefixo`.
- `convencoes`: lista dos arquivos de convenção encontrados.
- `verificar`, `testar`, `testes_extras` (e quando se aplicam: ex. "bloco toca banco ou API"), `validar`.
- `toolchain`: arquivo de versão do runtime, se houver (`.node-version`, o arquivo do nvm, `rust-toolchain.toml`, `.python-version`, `.tool-versions`, `go.mod`).
- `regras_dominio`: o texto da seção `## Regras de domínio` do `AGENTS.md`, sem os comentários HTML; repassado a implementadores e revisor.
- `areas_sensiveis`: caminhos que sempre exigem o implementador pesado, vindos da spec ou dos arquivos de convenção.
- `template_pr`: `.github/pull_request_template.md` (ou `docs/`/raiz) se existir.
- `idioma`: idioma de UI e mensagens, se os arquivos de convenção definirem.

## Preparação

1. Resolva a spec pelo argumento. Leia o resumo e o **Mapa de dependências**. Monte, por fase, a lista de blocos com: número, nível, dependências e **Risco total**.
2. Monte o **perfil do projeto**.
3. Confirme que a árvore está limpa (`git status`; arquivos não rastreados fora do diff da spec, como `.DS_Store`, não contam) e atualize a base: `git fetch origin` e, se a base existe no remoto, `git switch <base> && git pull --ff-only`. Base só local → use-a como está.
4. Monte o **plano de branches** (PRs empilhados, porque nenhuma fase é mergeada automaticamente):
   - Fase sem dependência de outra fase → `<prefixo>/fase-<N>` a partir de `base`.
   - Fase que depende de uma fase → a partir da branch dessa fase.
   - Fase que depende de várias → a partir da mais recente da pilha e `git merge --no-ff` das demais. O PR usa essa branch como base; as outras chegam só pela `base`, depois de mergeadas.
   - Fase dependida já mergeada na `base` → parta da `base`.
   - Branch já existente: continue nela se os commits batem com blocos da spec; senão pare e pergunte.
5. Mostre ao usuário o plano (spec, perfil resumido, fases, branches, blocos, risco, agente) e **siga sem esperar resposta**.

## Escolha do implementador

Use o **maior** entre o "Risco total" do bloco e o nível mais alto de qualquer linha da tabela de riscos dele.

| Risco efetivo | Agente |
| --- | --- |
| Baixo, Médio | `lodge:spec-implementer-light` (Haiku) |
| Alto | `lodge:spec-implementer-heavy` (Sonnet) |

Independentemente do risco, use `lodge:spec-implementer-heavy` quando o bloco tocar `areas_sensiveis` do perfil ou qualquer uma destas categorias: dinheiro ou cobrança, migrations ou schema de banco, autenticação e autorização, criptografia e segredos, rotas ou APIs públicas, jobs em segundo plano, concorrência, gerenciamento de processos ou execução de comandos externos.

Se um bloco `light` falhar a revisão **3 vezes**, escale: descarte a tentativa e redespache para `lodge:spec-implementer-heavy`.

## Loop por nível (dentro de cada fase)

Fases independentes entre si podem rodar em paralelo. Para cada nível da fase, em ordem:

1. **Despacho**: para cada bloco do nível, chame o Agent tool com o `subagent_type` escolhido e `isolation: "worktree"` quando houver mais de um bloco rodando ao mesmo tempo. Prompt: o **perfil do projeto**, número do bloco, branch base e "siga suas instruções de agente". Blocos que a spec diz tocarem os mesmos arquivos rodam **em sequência**.
2. **Revisão**: quando o implementador terminar, chame `lodge:spec-reviewer` com o perfil, número do bloco e o intervalo de commits do bloco.
3. **Decisão** (objetiva, não por impressão):
   - `APROVADO` com verificação verde → vá para os **testes** (passo 4).
   - `MUDANÇAS NECESSÁRIAS` → envie os achados ao **mesmo implementador** via `SendMessage` e volte ao passo 2.
   - Limite de 5 rodadas por bloco (contando a escalada e as rodadas por falha de teste). Estourou: marque o bloco como **bloqueado** e siga com o que não depende dele.
4. **Testes (só depois do `APROVADO`)**: despache o `lodge:spec-test-runner` (Haiku) na branch/worktree do bloco com `testar` e, quando o bloco se encaixar na condição, `testes_extras`.
   - `VERDE` → bloco pronto.
   - `FALHOU` → envie ao **mesmo implementador** a seção `FALHAS` do relatório; depois volte ao passo 2.
5. **Integração**: com os blocos do nível aprovados, traga os commits para a branch da fase (`git merge --no-ff` ou `cherry-pick`, em ordem de número de bloco). Conflito não trivial → despache o implementador do bloco mais recente para resolver e revise de novo.
6. Despache o `lodge:spec-test-runner` na branch da fase com `verificar`, `testar` e `testes_extras`. Falhou → identifique o bloco responsável e volte ao loop dele.
7. **Não remova as worktrees ainda**.

## Fase pronta → PR automático

Uma fase está **pronta** somente quando:

- todos os blocos dela estão `APROVADO`;
- a verificação do passo 6 está verde na branch da fase;
- o `lodge:spec-reviewer`, rodado sobre o diff completo da fase (base da fase..HEAD, foco na interação entre blocos), retorna `APROVADO`. Achados → loop do bloco responsável e nova revisão da fase.

Pronta → despache **imediatamente** o `lodge:spec-pr-creator` com: o perfil, fase, branch, branch base do PR, blocos incluídos, veredito da revisão final, pendências não bloqueantes e a lista de PRs de que esta fase depende.

- PR de fase empilhada: base do PR = a branch da fase da qual ela depende, nunca a `base`; só a primeira fase da pilha usa a `base`. Fase dependida já mergeada → `base`. O corpo ganha a seção `## Dependência` ("Montado sobre o PR <url>. Mergear antes.").
- `validar` falhou → bloco responsável volta ao loop; depois redespache o `lodge:spec-pr-creator`.
- PR aberto → **Limpeza de worktrees** da fase.
- PR aberto → se as ferramentas `ccd_pr` existirem, vincule com `get_status`/`bind_pr` (opcional); informe a URL em uma linha e passe à próxima fase.

## Limpeza de worktrees

Worktrees de bloco (`.claude/worktrees/agent-*`) podem pesar bastante (dependências, artefatos de build). Remova-as **somente depois que o `lodge:spec-pr-creator` devolver a URL do PR da fase**. Até lá elas são a segunda cópia do trabalho.

Para cada worktree dos blocos da fase, remova **somente se todas** as condições valerem:

- o PR da fase foi aberto e `git rev-list --count origin/<branch-da-fase>..<branch-da-fase>` retorna `0`;
- o bloco está `APROVADO` e o `lodge:spec-test-runner` reportou `VERDE` na branch da fase depois da integração;
- `git merge-base --is-ancestor <branch-da-worktree> <branch-da-fase>`;
- `git -C <worktree> status --porcelain` está vazio;
- o bloco não está bloqueado nem aguardando nova rodada.

Remoção: `git worktree remove <caminho>` (sem `--force`) e `git worktree prune`. Se algo falhar, **não force**: mantenha e liste no relatório com o motivo. Não apague branches. Worktrees de blocos bloqueados ficam intactas.

## Falhas

- Bloco bloqueado: não abra PR da fase dele. Continue as fases que **não** dependem dela; pule as que dependem.
- Ao final, reporte cada bloco bloqueado com: rodadas, últimos achados do revisor e o que precisa de decisão humana.
- Spec contraditória ou impossível como escrita: bloqueie o bloco e reporte; não reescreva a spec.

## Relatório final

Uma tabela por fase: PR (URL ou "não aberto" + motivo), blocos, rodadas de revisão por bloco, escaladas. Depois, a ordem de merge dos PRs. Por fim, as worktrees removidas (quantidade e espaço liberado) e as mantidas, com o motivo.

## Regras do orquestrador

- Não edite código; correções sempre via implementador.
- Não rode testes; sempre via `lodge:spec-test-runner`.
- Não confie no relato do implementador: o veredito do revisor e os comandos decidem.
- Testes rodam somente após `APROVADO` (passo 4), na integração (passo 6) e no `validar` do PR.
- Uma linha para o usuário por evento relevante (bloco despachado, aprovado, escalado, bloqueado, PR aberto).
- Commits sem trailer `Co-Authored-By` de IA (regra das specs).
- Nunca faça merge, auto-merge ou push na branch padrão ou na `base`.
- Remova worktrees só pela seção "Limpeza de worktrees".
