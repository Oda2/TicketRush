# Assets da Google Play — TicketRush

Material da ficha do TicketRush no Google Play Console, reunido aqui para
não se perder. Os textos prontos para colar (nome, descrições, notas da
versão, respostas do App content e checklist do primeiro upload) estão em
[`play-console-kit.md`](play-console-kit.md).

## Conteúdo

| Arquivo | O que é |
|---|---|
| `privacy.html` | Página de política de privacidade (URL pública exigida pelo Play) |
| `play-console-kit.md` | Textos e respostas prontos para o Play Console |
| `icon-512.png.b64` | Ícone da loja 512×512 (PNG RGB, sem alfa), codificado em base64 |
| `feature-graphic-1024x500.png.b64` | Feature graphic 1024×500 (PNG RGB, sem alfa), codificado em base64 |

## Por que os PNGs estão em `.b64`?

A rota de subida usada para abrir o PR só transporta texto UTF-8, então os
PNGs viajaram codificados em base64. Para recuperar os arquivos originais,
rode na raiz do repositório (Linux/macOS/Git Bash):

```bash
base64 -d assets/play/icon-512.png.b64 > assets/play/icon-512.png
base64 -d assets/play/feature-graphic-1024x500.png.b64 > assets/play/feature-graphic-1024x500.png
```

No PowerShell:

```powershell
[IO.File]::WriteAllBytes("assets/play/icon-512.png", [Convert]::FromBase64String((Get-Content -Raw assets/play/icon-512.png.b64)))
[IO.File]::WriteAllBytes("assets/play/feature-graphic-1024x500.png", [Convert]::FromBase64String((Get-Content -Raw assets/play/feature-graphic-1024x500.png.b64)))
```

Depois do decode, commite os dois `.png` e apague os `.b64` se quiser —
o decode reproduz os PNGs byte a byte (conferido por SHA-256 na geração).

## Política de privacidade no GitHub Pages

O workflow Release publica no Pages só a pasta `./build` do export Web
(com `force_orphan`), então `privacy.html` solto no repositório não vai
para o ar sozinho. O `release.yml` atualizado copia
`assets/play/privacy.html` para dentro do `build` antes do deploy; com
isso a página fica em:

https://oda2.github.io/TicketRush/privacy.html

Ordem para funcionar: mergear o PR destes assets, subir o `release.yml`
atualizado e só então gerar a próxima tag (ou rodar o Release). A página
só aparece no Pages depois de um deploy com o workflow novo.

## Pendências antes de publicar

- [ ] Trocar `[SEU E-MAIL DE CONTATO]` em `privacy.html` pelo e-mail
      público de contato (o mesmo da ficha no Play Console).
- [ ] Decodificar os PNGs (comandos acima) e subir no Play Console.
- [ ] Screenshots landscape (mínimo 2, sugerido 1920×1080) — ainda não
      existem; tirar do aparelho ou da versão Web.
- [ ] Confirmar o package `com.oda2.ticketrush` antes do primeiro upload
      do `.aab` (depois dele, o nome do pacote é permanente).
