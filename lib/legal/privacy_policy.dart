/// Política de privacidade mostrada dentro do app. O texto é o mesmo de
/// `docs/politica-de-privacidade.md`; o teste em `test/ui/privacy_policy_test.dart`
/// garante que os dois não divergem. Ao mudar um, mude o outro.
const privacyPolicyDate = '24 de dezembro de 2026';
const privacyPolicyContact = 'contato@nicacio.eng.br';

sealed class PolicyBlock {
  const PolicyBlock();
}

class PolicyText extends PolicyBlock {
  const PolicyText(this.text);
  final String text;
}

class PolicyBullets extends PolicyBlock {
  const PolicyBullets(this.items);
  final List<String> items;
}

class PolicyTable extends PolicyBlock {
  const PolicyTable(this.rows);
  final List<(String, String)> rows;
}

class PolicySection {
  const PolicySection(this.title, this.blocks);
  final String title;
  final List<PolicyBlock> blocks;
}

const privacyPolicySections = <PolicySection>[
  PolicySection('Quem desenvolve o app', [
    PolicyText('O app é desenvolvido por Daniel Benchimol Nicácio, como projeto de código aberto.'),
    PolicyText('Contato para dúvidas sobre esta política: $privacyPolicyContact'),
  ]),
  PolicySection('Resumo', [
    PolicyBullets([
      'Os dados que você cadastra ficam somente no seu celular.',
      'O app não tem conta, login nem servidor. O desenvolvedor não recebe nenhum dado de quem usa o app.',
      'O app não envia dados pela internet. Ele não pede acesso à internet.',
      'Não há anúncios, rastreamento, análise de uso nem relatório de falhas enviado a terceiros.',
      'Um arquivo com os seus dados só sai do celular quando você toca em "Exportar dados" e escolhe para onde enviar.',
    ]),
  ]),
  PolicySection('Quais dados são tratados', [
    PolicyText('Tudo o que você digita ou escolhe no app, por exemplo:'),
    PolicyBullets([
      'Pessoas e pets: nome, se é pessoa ou pet, cor escolhida na tela e o vínculo com os remédios.',
      'Remédios: nome, concentração, tipo, quantidade por dose, horários, datas de início e de término, dias da semana, finalidade, médico ou veterinário que receitou, instruções, categoria e estoque.',
      'Doses: o registro de cada dose tomada, pulada ou adiada.',
      'Receitas: foto ou arquivo PDF da receita, se você anexar. É opcional.',
      'Configurações: formato e som do alarme e tema do aparelho.',
    ]),
    PolicyText(
      'Como os dados dizem respeito à saúde, eles são dados pessoais sensíveis pela LGPD (art. 5º, II). '
      'Por isso o app guarda o mínimo necessário e protege as receitas, como descrito na seção 5.',
    ),
    PolicyText('Os campos de médico, finalidade, categoria, instruções e receitas são opcionais.'),
  ]),
  PolicySection('Para que os dados são usados', [
    PolicyText(
      'Somente para o funcionamento do app: lembrar os horários, registrar as doses, avisar quando for '
      'preciso comprar, mostrar o histórico e permitir a troca de aparelho.',
    ),
    PolicyText(
      'Os dados não são usados para publicidade, perfil de consumo, análise de comportamento nem '
      'treinamento de sistemas de inteligência artificial.',
    ),
  ]),
  PolicySection('Onde e como os dados são guardados', [
    PolicyBullets([
      'Banco de dados local: os cadastros e as doses ficam em um banco SQLite, dentro da área privada do app no seu celular.',
      'Receitas: cada receita é guardada como arquivo cifrado com AES-256-GCM. A chave fica no armazenamento seguro do Android (Keystore).',
      'Backup automático: o backup automático do Android está desligado para este app. Os dados não vão para a nuvem do Google por esse caminho.',
      'Fotos: a foto da câmera é reduzida e regravada sem metadados (como localização e data exata). A foto temporária da câmera é apagada depois de usada.',
    ]),
  ]),
  PolicySection('Compartilhamento', [
    PolicyText('O app não compartilha dados com terceiros.'),
    PolicyText('A única saída de dados é a exportação, que você inicia. O arquivo de exportação:'),
    PolicyBullets([
      'contém os seus dados em formato JSON;',
      'pode ser protegido com senha, com criptografia (PBKDF2-SHA256 e AES-256-GCM);',
      'só leva as receitas se você escolher isso, e nesse caso a senha é obrigatória;',
      'é entregue ao aplicativo que você escolher pela tela de compartilhamento do Android. Depois disso, a guarda do arquivo é sua.',
    ]),
    PolicyText(
      'Relógio pareado. Se o seu celular está pareado com um relógio (por exemplo, Galaxy Watch ou outro com Wear OS), o Android pode mostrar nele os alarmes do app, com o nome do remédio e os botões Tomei, Adiar e Pular. Essa cópia é feita pelo sistema do seu celular, entre os seus aparelhos. O app não envia nada pela internet. Para não mostrar no relógio, desligue as notificações do app no aplicativo do relógio (no Galaxy Watch, o Galaxy Wearable).',
    ),
  ]),
  PolicySection('Permissões do aparelho', [
    PolicyTable([
      ('Notificações', 'Mostrar o alarme de cada dose'),
      ('Alarmes exatos', 'Tocar na hora certa da dose'),
      ('Tela cheia', 'Mostrar o alarme por cima da tela de bloqueio, quando você escolher esse formato'),
      ('Vibração', 'Vibrar junto com o alarme'),
      ('Inicialização do aparelho', 'Recriar os alarmes depois que o celular for reiniciado'),
    ]),
    PolicyText(
      'O app não pede acesso à internet, à galeria de fotos, aos contatos, à localização nem ao microfone. '
      'A câmera é usada pelo aplicativo de câmera do próprio Android, sem permissão adicional.',
    ),
  ]),
  PolicySection('Por quanto tempo os dados ficam guardados', [
    PolicyText('Até você apagar. Você pode:'),
    PolicyBullets([
      'excluir uma pessoa, um pet, um remédio ou uma receita;',
      'usar Ajustes → Seus dados → Apagar tudo, que remove pessoas, pets, remédios, histórico, receitas, categorias, configurações e a chave de cifragem;',
      'desinstalar o app, o que remove os dados do aparelho.',
    ]),
  ]),
  PolicySection('Seus direitos (LGPD, art. 18)', [
    PolicyBullets([
      'Confirmar e acessar os dados: eles aparecem nas telas do app.',
      'Corrigir os dados: edite o cadastro.',
      'Anonimizar, bloquear ou eliminar dados: exclua o que quiser ou use "Apagar tudo".',
      'Portabilidade: exporte um arquivo com os seus dados.',
      'Informação sobre compartilhamento: esta política descreve as únicas saídas de dados.',
      'Revogar o consentimento: basta apagar os dados ou desinstalar o app.',
    ]),
    PolicyText(
      'Como o desenvolvedor não recebe os seus dados, ele não consegue acessá-los nem apagá-los. '
      'Esses pedidos são feitos diretamente no app.',
    ),
  ]),
  PolicySection('Uso pela família e dados de crianças', [
    PolicyText(
      'O app pode ser usado para cadastrar remédios de crianças e de outras pessoas da família. Quem faz '
      'esse cadastro é quem usa o app e deve ter a ciência e a autorização da pessoa ou do responsável. '
      'O app não é direcionado a crianças e não coleta dados de ninguém.',
    ),
  ]),
  PolicySection('Base legal', [
    PolicyText(
      'Como o tratamento acontece no seu aparelho, para fins pessoais e sem finalidade econômica, a LGPD '
      'pode não se aplicar diretamente (art. 4º, I). Mesmo assim, o app segue os princípios da lei: '
      'finalidade, necessidade, segurança e transparência.',
    ),
  ]),
  PolicySection('Segurança', [
    PolicyText(
      'Além da cifragem das receitas, o app não tem conta, não tem servidor e não tem acesso à internet, '
      'o que reduz a superfície de ataque. Nenhum sistema é totalmente seguro: proteja o seu celular com '
      'senha de tela e mantenha o Android atualizado. Se você exportar um arquivo, guarde-o com cuidado e '
      'apague as cópias que não precisar mais.',
    ),
  ]),
  PolicySection('Alterações desta política', [
    PolicyText(
      'Se o app passar a tratar algum dado de forma diferente, esta política será atualizada e a data no '
      'topo mudará. Mudanças que envolvam envio de dados só acontecerão com nova versão do app e aviso '
      'claro dentro dele.',
    ),
  ]),
  PolicySection('Limitações', [
    PolicyText(
      'Esta política descreve o funcionamento do app. Ela não é parecer jurídico. Em caso de dúvida sobre '
      'a sua situação específica, consulte um advogado.',
    ),
  ]),
];
