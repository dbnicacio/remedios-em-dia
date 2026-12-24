# Remédios em Dia

Aplicativo Android para famílias organizarem os horários dos remédios das pessoas e dos pets: alarmes na hora de cada dose, registro de doses (tomada, pulada ou adiada), aviso de compra antes de acabar o estoque, histórico com busca por data, categorias, receitas anexadas e troca de celular por arquivo protegido por senha.

**Os dados ficam só no celular.** O app não tem conta, não tem servidor e não pede acesso à internet. Veja a [política de privacidade](docs/politica-de-privacidade.md).

> O app não indica remédio nem dose. Siga sempre a receita e a orientação do médico ou do veterinário.

**[Baixar para Android](https://github.com/dbnicacio/remedios-em-dia/releases/latest/download/remedios-em-dia.apk)** · [Como instalar](https://dbnicacio.github.io/remedios-em-dia/manual/#instalar)

![Remédios em Dia](docs/loja/destaque-1024x500.png)

**Site:** https://dbnicacio.github.io/remedios-em-dia (apresentação, manual, protótipo navegável e política de privacidade).

## Status

Versão 1.1.0, distribuída por [GitHub Releases](https://github.com/dbnicacio/remedios-em-dia/releases). Não está na Google Play. A atualização da 1.0.4 para a 1.1.0 foi testada no emulador Android (Pixel 10 Pro) e em aparelho Samsung com Android 17.

## Como rodar

Pré-requisitos:

- Flutter (canal stable). O projeto usa o SDK definido em `pubspec.yaml`.
- JDK 21.
- Android SDK com `compileSdk` 37. A linha 23 do `pubspec.yaml` depende disso; veja a seção de atualização abaixo.

```bash
flutter pub get
flutter run
```

Testes e análise estática:

```bash
flutter analyze
flutter test
```

## Estrutura

O código segue arquitetura em camadas, com dependências apontando para o domínio:

```
lib/
  domain/     regras puras (agenda, estoque, alarmes, backup, receitas) e portas (interfaces)
  data/       implementações das portas: SQLite, JSON/criptografia do backup, cofre de receitas
  services/   alarmes do Android (notificações, horários exatos, tela cheia)
  state/      estado da aplicação (AppStore), que depende só das portas
  ui/         telas Flutter
  main.dart   composição: escolhe as implementações concretas
```

Regras de negócio ficam em `domain/` e são testadas sem Flutter nem banco. A camada de UI não conhece SQLite nem criptografia.

## Privacidade e segurança

- Receitas são guardadas cifradas (AES-256-GCM), com chave no armazenamento seguro do Android.
- O backup automático do Android está desligado (`allowBackup="false"`).
- Não há bibliotecas de rede, análise de uso nem relatório de falhas. Um teste automático (`test/privacy_guard_test.dart`) impede a inclusão acidental delas.
- Vulnerabilidades: veja [SECURITY.md](SECURITY.md).

## Contribuindo

Contribuições são bem-vindas. Leia antes o [guia de contribuição](CONTRIBUTING.md), principalmente as regras de privacidade e as de escopo.

## Licença

[MIT](LICENSE). Copyright (c) 2026 Daniel Benchimol Nicácio.

## Notas de atualização

- `pubspec.yaml` exige `compileSdk` 37 (linha 23). Antes de atualizar o Flutter ou o plugin de notificações, confira se o novo SDK ainda é compatível com essa exigência.
- Para gerar o APK de release, crie `android/key.properties` e a chave de upload, como descrito no `CONTRIBUTING.md`. Sem esse arquivo, o build de release usa a chave de debug e não serve para publicação.
