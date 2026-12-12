import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/formatting/datas.dart';
import '../../../core/layout/larguras.dart';
import '../../../core/widgets/avatar_iniciais.dart';
import '../data/equipe_repository.dart';
import '../data/estado_organizacao.dart';
import '../domain/equipe.dart';
import 'dialogo_cadastrar_tecnico.dart';
import 'dialogo_convite.dart';

/// Equipe da empresa: convidar técnicos, cancelar convites e desativar
/// quem não faz mais parte. Só administradores.
class EquipePage extends ConsumerStatefulWidget {
  const EquipePage({super.key});

  @override
  ConsumerState<EquipePage> createState() => _EquipePageState();
}

class _EquipePageState extends ConsumerState<EquipePage> {
  bool _criando = false;

  void _recarregar() {
    ref.invalidate(membrosEquipeProvider);
    ref.invalidate(convitesPendentesProvider);
  }

  Future<void> _convidar() async {
    final mensagens = ScaffoldMessenger.of(context);
    final nomeEmpresa =
        ref.read(membroAtualProvider)?.nomeOrganizacao ?? 'sua empresa';

    setState(() => _criando = true);
    try {
      final convite = await ref.read(equipeRepositoryProvider).criarConvite();
      ref.invalidate(convitesPendentesProvider);
      if (!mounted) return;
      await mostrarConvite(context, convite: convite, nomeEmpresa: nomeEmpresa);
    } on FalhaEquipe catch (falha) {
      mensagens.showSnackBar(SnackBar(content: Text(falha.mensagem)));
    } finally {
      if (mounted) setState(() => _criando = false);
    }
  }

  Future<void> _cadastrar() async {
    final mensagens = ScaffoldMessenger.of(context);
    final email = await cadastrarTecnico(context);
    if (email == null) return;
    ref.invalidate(membrosEquipeProvider);
    mensagens.showSnackBar(
      SnackBar(content: Text('Convite enviado para $email.')),
    );
  }

  Future<void> _cancelarConvite(ConvitePendente convite) async {
    final mensagens = ScaffoldMessenger.of(context);
    final confirmou = await _confirmar(
      titulo: 'Cancelar este convite?',
      texto: 'Quem recebeu o link não vai mais conseguir entrar com ele.',
      acao: 'Cancelar convite',
    );
    if (!confirmou) return;

    try {
      await ref.read(equipeRepositoryProvider).cancelarConvite(convite.id);
      ref.invalidate(convitesPendentesProvider);
      mensagens.showSnackBar(
        const SnackBar(content: Text('Convite cancelado.')),
      );
    } on FalhaEquipe catch (falha) {
      mensagens.showSnackBar(SnackBar(content: Text(falha.mensagem)));
    }
  }

  Future<void> _desativar(MembroEquipe membro) async {
    final mensagens = ScaffoldMessenger.of(context);
    final confirmou = await _confirmar(
      titulo: 'Desativar ${membro.nome}?',
      texto:
          'A pessoa perde o acesso à empresa na hora. As OS e o histórico '
          'continuam salvos. Para trazer de volta, envie um novo convite.',
      acao: 'Desativar',
    );
    if (!confirmou) return;

    try {
      await ref
          .read(equipeRepositoryProvider)
          .definirAtivo(membro.id, ativo: false);
      ref.invalidate(membrosEquipeProvider);
      mensagens.showSnackBar(
        SnackBar(content: Text('${membro.nome} foi desativado.')),
      );
    } on FalhaEquipe catch (falha) {
      mensagens.showSnackBar(SnackBar(content: Text(falha.mensagem)));
    }
  }

  Future<bool> _confirmar({
    required String titulo,
    required String texto,
    required String acao,
  }) async {
    final resposta = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Voltar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(acao),
          ),
        ],
      ),
    );
    return resposta ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final ehAdmin = ref.watch(membroAtualProvider)?.ehAdmin ?? false;

    if (!ehAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Equipe')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Só administradores gerenciam a equipe.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    final membros = ref.watch(membrosEquipeProvider);
    final convites = ref.watch(convitesPendentesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Equipe')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Larguras.conteudo),
          child: RefreshIndicator(
            onRefresh: () async {
              _recarregar();
              await ref.read(membrosEquipeProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Text(
                  'Cadastre o técnico pelo e-mail: ele recebe um link para '
                  'criar a senha. Se preferir, gere um convite por link ou '
                  'QR code, que vale por 48 horas.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _criando ? null : _cadastrar,
                  icon: const Icon(Icons.person_add_alt_1_rounded),
                  label: const Text('Cadastrar técnico'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _criando ? null : _convidar,
                  icon: const Icon(Icons.qr_code_2_rounded),
                  label: const Text('Convidar por link'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
                ...convites.when(
                  data: (lista) => <Widget>[
                    if (lista.isNotEmpty) ...[
                      const SizedBox(height: 32),
                      Text(
                        'Convites pendentes',
                        style: tema.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      for (final convite in lista)
                        _CartaoConvite(
                          convite: convite,
                          aoCancelar: () => _cancelarConvite(convite),
                        ),
                    ],
                  ],
                  loading: () => const <Widget>[],
                  error: (erro, pilha) => const <Widget>[],
                ),
                const SizedBox(height: 32),
                Text('Membros', style: tema.textTheme.titleMedium),
                const SizedBox(height: 12),
                ...membros.when(
                  data: (lista) => <Widget>[
                    for (final membro in lista)
                      _CartaoMembro(
                        membro: membro,
                        aoDesativar: () => _desativar(membro),
                      ),
                  ],
                  loading: () => const <Widget>[
                    Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                  error: (erro, pilha) => <Widget>[
                    const Text('Não foi possível carregar a equipe.'),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: _recarregar,
                        child: const Text('Tentar de novo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CartaoConvite extends StatelessWidget {
  const _CartaoConvite({required this.convite, required this.aoCancelar});

  final ConvitePendente convite;
  final VoidCallback aoCancelar;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        leading: const Icon(Icons.mark_email_unread_outlined),
        title: Text('Convite criado ${dataHoraCurta(convite.criadoEm)}'),
        subtitle: Text('Vale até ${dataHoraCompleta(convite.expiraEm)}'),
        trailing: TextButton(
          onPressed: aoCancelar,
          child: const Text('Cancelar'),
        ),
      ),
    );
  }
}

class _CartaoMembro extends StatelessWidget {
  const _CartaoMembro({required this.membro, required this.aoDesativar});

  final MembroEquipe membro;
  final VoidCallback aoDesativar;

  @override
  Widget build(BuildContext context) {
    final detalhes = [
      membro.papel,
      if (membro.email.isNotEmpty) membro.email,
      if (!membro.ativo) 'desativado',
      if (membro.ativo && membro.aguardandoPrimeiroAcesso)
        'aguardando o primeiro acesso',
    ].join(' · ');

    return Opacity(
      opacity: membro.ativo ? 1 : 0.55,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: AvatarIniciais(nome: membro.nome, tamanho: 40),
          title: Text(membro.eu ? '${membro.nome} (você)' : membro.nome),
          subtitle: Text(detalhes),
          trailing: membro.ativo && !membro.eu
              ? IconButton(
                  tooltip: 'Desativar ${membro.nome}',
                  icon: const Icon(Icons.person_off_outlined),
                  onPressed: aoDesativar,
                )
              : null,
        ),
      ),
    );
  }
}
