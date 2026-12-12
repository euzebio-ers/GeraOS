import '../../../core/router/rotas.dart';

/// Uma pessoa da equipe, como aparece na tela Equipe.
class MembroEquipe {
  const MembroEquipe({
    required this.id,
    required this.nome,
    required this.email,
    required this.ehAdmin,
    required this.ativo,
    required this.eu,
    this.aguardandoPrimeiroAcesso = false,
  });

  factory MembroEquipe.deJson(Map<String, dynamic> json) => MembroEquipe(
    id: json['id'] as String,
    nome: json['nome'] as String,
    email: json['email'] as String? ?? '',
    ehAdmin: json['papel'] == 'administrador',
    ativo: json['ativo'] as bool,
    eu: json['eu'] as bool? ?? false,
    aguardandoPrimeiroAcesso:
        json['aguardando_primeiro_acesso'] as bool? ?? false,
  );

  final String id;
  final String nome;
  final String email;
  final bool ehAdmin;
  final bool ativo;

  /// É a pessoa logada.
  final bool eu;

  /// Cadastrado pelo administrador, mas ainda não entrou para criar a senha.
  final bool aguardandoPrimeiroAcesso;

  String get papel => ehAdmin ? 'Administrador' : 'Técnico';
}

/// Convite que ainda pode ser usado.
class ConvitePendente {
  const ConvitePendente({
    required this.id,
    required this.criadoEm,
    required this.expiraEm,
  });

  factory ConvitePendente.deJson(Map<String, dynamic> json) => ConvitePendente(
    id: json['id'] as String,
    criadoEm: DateTime.parse(json['criado_em'] as String),
    expiraEm: DateTime.parse(json['expira_em'] as String),
  );

  final String id;
  final DateTime criadoEm;
  final DateTime expiraEm;
}

/// Convite recém-criado. O código só existe aqui: o banco guarda apenas
/// o hash, então ele nunca mais pode ser mostrado depois.
class ConviteCriado {
  const ConviteCriado({
    required this.id,
    required this.token,
    required this.expiraEm,
  });

  factory ConviteCriado.deJson(Map<String, dynamic> json) => ConviteCriado(
    id: json['id'] as String,
    token: json['token'] as String,
    expiraEm: DateTime.parse(json['expira_em'] as String),
  );

  final String id;
  final String token;
  final DateTime expiraEm;

  /// O link completo, por exemplo "https://geraos.vercel.app/convite/ab12…".
  String link(String origem) => '$origem${Rotas.convite(token)}';
}

/// O que a pessoa convidada vê antes de aceitar o convite.
class ConviteRecebido {
  const ConviteRecebido({required this.nomeEmpresa, required this.expiraEm});

  factory ConviteRecebido.deJson(Map<String, dynamic> json) => ConviteRecebido(
    nomeEmpresa: json['organizacao'] as String,
    expiraEm: DateTime.parse(json['expira_em'] as String),
  );

  final String nomeEmpresa;
  final DateTime expiraEm;
}
