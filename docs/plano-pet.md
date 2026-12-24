# Plano: controle de remédios para pets

Status: fase 0 implementada e testada (ainda sem commit). Fases 1 a 3 são proposta.

## Ideia central

O pet é um **perfil**, como uma pessoa. Alarmes, doses, estoque, receitas e histórico já são ligados ao perfil, então continuam funcionando sem mudança de estrutura. Muda o tipo do perfil, alguns textos e algumas opções do cadastro.

## Fase 0: corrigir antes (feita)

Feito: os dois problemas abaixo foram reproduzidos em teste e corrigidos, e a pausa do remédio, que também se perdia, passou a ir no arquivo. O `backupVersion` continua 1; um app antigo ignora os campos novos e ainda importa tudo como diário.

Remédios de pet costumam ter intervalo longo (vermífugo a cada 90 dias, antipulgas a cada 30), e é aí que aparecem dois problemas.

1. **O arquivo de troca de celular perde a repetição.** `lib/data/backup.dart` exporta horários, início e fim, mas não `kind`, `weekdays` nem `everyDays`. Ao importar, um remédio "a cada 90 dias" ou "às segundas" vira **diário**. A cor do perfil também se perde.
2. **Dose a mais de 30 dias pode não ter alarme.** `planAlarms`, em `lib/domain/schedule.dart`, só agenda 30 dias à frente. O aviso "abra o app" só é criado quando há alguma dose nesse período. Quem tem só um remédio trimestral e não abre o app fica sem alarme.

Correções:

- Exportar e importar a repetição e a cor, aceitando os arquivos antigos.
- Sempre agendar pelo menos a próxima dose de cada remédio, mesmo além de 30 dias.
- Testes para os dois casos.

## Fase 1: tipo do perfil

- `ProfileKind { person, pet }` em `lib/domain/models.dart`.
- Banco na versão 5: `ALTER TABLE profiles ADD COLUMN kind TEXT NOT NULL DEFAULT 'person'`. Os perfis atuais continuam sendo pessoas.
- `AppRepository.addProfile`, `Repository`, `AppStore` e os repositórios falsos dos testes passam a receber o tipo.
- Arquivo de troca: subir `backupVersion` e continuar aceitando a versão atual. Hoje a leitura exige versão igual, então essa condição precisa mudar. Com isso, o app antigo pede atualização em vez de importar um pet como pessoa.

## Fase 2: telas e textos

| Onde | Pessoa | Pet |
|---|---|---|
| Tela "Família" | Adicionar pessoa | Adicionar pet (título passa a "Família e pets") |
| Ícone do perfil | pessoa | pata (`Icons.pets`) |
| Cadastro | Médico que receitou | Veterinário |
| Alarme e notificação | Tomei, Tomei só este | Dei, Dei só este |
| Categorias sugeridas | atuais | mais "Vermífugo", "Antipulgas e carrapatos" e "Vacina" |

Revisar também a tela de boas-vindas, a confirmação de exclusão, o histórico e a tela "Sobre".

Cuidados:

- Um alarme agrupa doses por perfil e horário, então o texto do botão pode seguir o tipo do perfil.
- Quem já criou uma categoria própria chamada "Vermífugo" não pode ter o arquivo recusado como danificado quando ela passar a ser uma categoria comum.

## Fase 3: documentos e versão

- Política de privacidade nos três lugares (`lib/legal/privacy_policy.dart`, `.md` e `.html`), README e texto da loja.
- Versão 1.1.0.

## Fora desta entrega

Espécie, raça, peso e dose calculada por peso, carteira de vacinação, consultas e uma unidade nova como "pipeta" (dá para usar "aplicação").

## Verificação

`flutter analyze`, `flutter test`, migração do banco 4 para 5, importação de arquivo antigo e um teste no aparelho com alarme de pet.
