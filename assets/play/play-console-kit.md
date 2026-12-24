# TicketRush — Kit de cadastro no Google Play Console

Preparado em 24/12/2026 a partir do repositório Oda2/TicketRush (Godot 4.3,
preset Android AAB, package `com.oda2.ticketrush`). Os assets gráficos e a
página de privacidade ficam nesta pasta (`assets/play/`); veja o
[`README.md`](README.md) da pasta para o decode dos PNGs e as pendências.

## A tag v0.0.1 gera o quê?

Não gera APK: gera um **.aab (Android App Bundle) assinado**, que é o formato
que o Google Play exige para publicação. APK é o formato de instalação direta;
para a loja, o upload é do .aab e o Play gera os APKs otimizados por aparelho.

Ao empurrar a tag `v0.0.1`, o workflow Release roda 3 jobs:

1. **test** — import do Godot + smoke tests (317 checks).
2. **build-and-deploy** — export Web e deploy no GitHub Pages.
3. **android** — export AAB assinado com a chave de upload (secrets
   `ANDROID_KEYSTORE_BASE64` / `ANDROID_KEY_ALIAS` / `ANDROID_KEY_PASSWORD`),
   salvo como artifact `android-aab` do run (90 dias) e anexado à GitHub
   Release da tag.

Versão carimbada: o workflow remove o `v` da tag, então `versionName = 0.0.1`
e `versionCode = número do run` (sempre crescente, como o Play exige).
A tag **não** publica no Play: você baixa o `.aab` da Release/artifact e sobe
manualmente no Play Console. Ressalva: é o primeiro run do job Android;
o primeiro run falhou porque o Godot 4.3 recusa target SDK acima de 34;
a correção (PR #7 + release.yml novo) exporta com Godot 4.6.3 e target
SDK 36, exigência do Play para apps novos desde 31/08/2026.

---

## Pronto para colar

### Nome do app (máx. 30 caracteres)

TicketRush: Trem Idle Clicker

(29 caracteres. Alternativa simples: `TicketRush`.)

### Descrição curta (máx. 80 caracteres)

Clique nos passageiros, junte bilhetes e faça sua estação crescer!

(66 caracteres.)

### Descrição completa (máx. 4000 caracteres)

Bem-vindo ao TicketRush, o clicker idle da estação de trem!

Os passageiros estão chegando na plataforma e o trem não espera. Toque nos passageiros para embarcar todo mundo, junte bilhetes, converta em moedas e faça sua estação crescer estação após estação.

COMO JOGA
• Toque nos passageiros dentro do seu raio de clique para embarcar vários de uma vez.
• Cada estação tem tempo limitado: embarque o máximo de passageiros antes de o trem partir.
• Passageiros embarcados rendem bilhetes e XP; no fim da estação, bilhetes viram moedas.
• Críticos, combos e dano em área deixam cada clique mais forte.

PROGRIDA COMO CONDUTOR
• Suba de nível como Condutor (até o nível 20) e ganhe pontos de especialização.
• Árvore de habilidades com 78 nós: Força, Raio, Tempo, Valor e Fluxo, além de três ramos de regras — Punho de Ferro, Maestro e Magnata.
• Desbloqueie 25 tipos de passageiros em 5 tiers, enfrente chefes a cada 10 estações e avance pela linha.

SISTEMAS PARA DOMINAR
• 36 passivas e cartas de regra para montar sua build a cada partida.
• Contratos e contrato diário com recompensas em moedas, XP e Selos.
• Álbum de passageiros com versões brilhantes (shiny) para colecionar.
• Prestígio "Nova Linha": recomece mais forte com Selos e melhorias meta permanentes.
• Renda idle/offline: seus condutores automáticos seguem trabalhando enquanto você está fora (até 8 horas).

SEM COMPLICAÇÃO
• Jogue offline, sem cadastro e sem login.
• Sem anúncios e sem compras no app.
• Progresso salvo automaticamente no aparelho.

Embarque agora e veja até onde sua linha consegue chegar!

### Notas da versão 0.0.1 (máx. 500 caracteres por idioma)

Primeira versão do TicketRush! Toque nos passageiros para embarcar todo mundo, junte bilhetes e moedas, evolua seu Condutor na árvore de habilidades com 78 nós, desbloqueie 25 tipos de passageiros, complete contratos e avance pela linha estação após estação. Bom embarque!

### Categoria e tags

- Tipo: **Jogo**
- Categoria: **Casual** (alternativa: Simulação)
- Tags sugeridas: clicker, idle, trem, estação, incremental, casual, offline

### Declarações do App content (respostas)

- **Anúncios**: Não, o app não contém anúncios.
- **Compras no app**: Não.
- **Acesso ao app**: Todas as funcionalidades estão disponíveis sem
  restrições (sem login, sem conta, sem paywall).
- **Classificação de conteúdo (IARC)**: jogo; violência cartoon leve
  (passageiros têm HP e números de dano, sem sangue); sem sexo, sem
  linguagem imprópria, sem drogas/álcool, sem apostas com dinheiro real,
  sem interação entre usuários, sem compartilhamento de localização,
  sem acesso irrestrito à internet. Resultado esperado: **Livre / Everyone**.
- **Público-alvo**: 13 anos ou mais (não direcionado a crianças; não entra
  no programa Families).
- **Segurança dos dados (Data Safety)**: o app **não coleta nem compartilha**
  dados do usuário. O progresso fica salvo localmente no aparelho
  (`user://save.json`), sem rede, sem analytics, sem SDKs de terceiros.
  Exclusão de dados: desinstalar ou usar "Reiniciar Progresso" no menu.
- **App de notícias / governo / finanças / saúde**: Não para todos.
- **Permissões**: nenhuma permissão sensível declarada no preset.

### Preço e distribuição

- **Preço**: Grátis (uma vez grátis, não pode virar pago depois no mesmo app).
- **Países**: todos, ou começar só pelo Brasil para o teste.
- **Faixa recomendada para o primeiro upload**: **Teste interno** primeiro
  (sobe o .aab, instala pelo link no seu aparelho e valida), depois teste
  fechado/produção. Se a conta de desenvolvedor for pessoal criada depois de
  13/11/2023 e ainda não tiver acesso à produção, o Play exige teste fechado
  com pelo menos 12 testadores opt-in por 14 dias contínuos antes de liberar
  produção. Como o BoardPocket já está em produção, é provável que sua conta
  já tenha esse acesso — o Console mostra na hora se a faixa de produção
  estiver bloqueada.

---

## Depende de você (não inventei)

- **E-mail de contato**: obrigatório e público na ficha. Use um e-mail que
  você leia (o do desenvolvedor ou um dedicado ao jogo).
- **Site / telefone de contato**: opcionais.
- **Nome do desenvolvedor** exibido: o da sua conta Play Console.

## Assets e página de privacidade

### Política de privacidade (URL obrigatória)

O Play exige uma URL pública ativa, mesmo sem coleta de dados. A página
pronta é o [`privacy.html`](privacy.html) desta pasta; o workflow Release
copia o arquivo para o build Web antes do deploy, então ela fica em
`https://oda2.github.io/TicketRush/privacy.html` depois do próximo deploy.
Falta trocar `[SEU E-MAIL DE CONTATO]` pelo e-mail público. Texto da página:

> **Política de Privacidade — TicketRush**
>
> O TicketRush não coleta, não armazena em servidores e não compartilha
> nenhum dado pessoal dos jogadores. O progresso do jogo é salvo apenas
> localmente, no próprio aparelho, e pode ser apagado a qualquer momento
> pela opção "Reiniciar Progresso" no menu do jogo ou desinstalando o app.
> O jogo não contém anúncios, não oferece compras no app, não exige cadastro
> ou login e funciona offline.
>
> Dúvidas: [SEU E-MAIL DE CONTATO]
>
> Última atualização: 24 de dezembro de 2026.

### Assets gráficos da ficha

- **Ícone da loja**: 512×512 px, até 1 MB. Pronto em
  `icon-512.png.b64` (bilhete amarelo sobre fundo navy, PNG RGB sem alfa);
  decodifique conforme o [`README.md`](README.md) desta pasta.
- **Feature graphic**: 1024×500 px, PNG **sem** transparência. Pronto em
  `feature-graphic-1024x500.png.b64`; decodifique do mesmo jeito.
- **Screenshots de celular**: mínimo 2, até 8; PNG/JPEG sem alpha, cada lado
  entre 320 e 3840 px, lado maior no máximo 2,3× o menor. Como o jogo é
  landscape (1280×720), o natural é 1920×1080 (16:9). Sugestão de 4 telas:
  estação com passageiros, árvore de habilidades, menu principal e álbum.
  Não existem ainda — tirar do aparelho ou da versão Web.

## Checklist do primeiro upload

1. Tag `v0.0.1` → aguardar o run Release verde → baixar o `.aab` da GitHub
   Release (ou do artifact `android-aab`).
2. Play Console → Criar app: nome, idioma padrão pt-BR, jogo, grátis.
3. Preencher ficha (textos acima), ícone, feature graphic e screenshots.
4. App content: privacidade (URL), anúncios, acesso, classificação,
   público-alvo e Data Safety com as respostas acima.
5. Teste interno → criar versão → subir o `.aab` → revisar e lançar para
   testadores → instalar e validar no aparelho.
6. Confirmar o package `com.oda2.ticketrush` antes do primeiro upload:
   depois dele, o nome do pacote é permanente.
