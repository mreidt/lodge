# Perfis de stack

Tabela usada pela skill `lodge-repo` no fluxo de repositório vazio: o objetivo do projeto vira um perfil, e o perfil sugere a stack padrão, as ferramentas e as alternativas. Editável sem mexer no fluxo da skill.

| Perfil | Padrão | Alternativas | Motivo | Ferramentas |
|---|---|---|---|---|
| Landing page / site de conteúdo | Astro + TypeScript + Tailwind, deploy estático | Next.js (se virar app), HTML + Vite (mínimo) | Gera HTML estático, com pouco JavaScript no cliente e boa indexação. | manifesto `package.json`; tipos com `tsconfig.json`; lint com ESLint; testes com Vitest |
| SPA | React + Vite + TypeScript | — | Build leve e rápido para aplicação interativa que roda no navegador. | manifesto `package.json`; tipos com `tsconfig.json`; lint com ESLint; testes com Vitest |
| API HTTP | Fastify + TypeScript + Zod | FastAPI (Python) | Servidor rápido, com validação de entrada tipada pelo Zod. | manifesto `package.json`; tipos com `tsconfig.json`; lint com ESLint; testes com Vitest |
| Worker / jobs | Node + TypeScript | Python | Processa filas e tarefas em segundo plano sem precisar de servidor HTTP. | manifesto `package.json`; tipos com `tsconfig.json`; lint com ESLint; testes com Vitest |
| CLI | TypeScript (Node) | Python (Typer), Rust | Um runtime só e distribuição simples do executável. | manifesto `package.json`; tipos com `tsconfig.json`; lint com ESLint; testes com Vitest |
| Biblioteca | TypeScript | Python | Tipos publicados junto ao pacote, úteis para quem consome a biblioteca. | manifesto `package.json`; tipos com `tsconfig.json` (e build de declarações); lint com ESLint; testes com Vitest |
