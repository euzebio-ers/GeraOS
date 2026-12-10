import 'package:flutter_test/flutter_test.dart';
import 'package:geraos/core/formatting/busca.dart';
import 'package:geraos/features/ordens_servico/domain/modelos_comuns.dart';
import 'package:geraos/features/ordens_servico/domain/sugestoes_equipamento.dart';

const _iphone12 = SugestaoEquipamento(
  nome: 'iPhone 12',
  usos: 3,
  daEmpresa: true,
);

List<String> _nomes(List<SugestaoEquipamento> sugestoes) => [
  for (final sugestao in sugestoes) sugestao.nome,
];

void main() {
  test('Os aparelhos da empresa vêm antes dos da lista geral', () {
    final resultado = sugerirEquipamentos(
      'ip',
      [_iphone12],
      gerais: const ['iPhone 13', 'Galaxy S21'],
    );

    expect(_nomes(resultado), ['iPhone 12', 'iPhone 13']);
  });

  test('O mesmo nome não aparece duas vezes: vale a grafia da empresa', () {
    final resultado = sugerirEquipamentos(
      'ip',
      [_iphone12],
      gerais: const ['iphone 12', 'iPhone 12 Pro'],
    );

    expect(_nomes(resultado), ['iPhone 12', 'iPhone 12 Pro']);
  });

  test('Um erro de digitação ainda acha o aparelho', () {
    final resultado = sugerirEquipamentos(
      'iphne',
      [_iphone12],
      gerais: const ['Galaxy S21'],
    );

    expect(_nomes(resultado), ['iPhone 12']);
  });

  test('Não tolera erro quando já existe algo que combina', () {
    final resultado = sugerirEquipamentos('iPhone 12', const [
      _iphone12,
      SugestaoEquipamento(nome: 'iPhone 13', usos: 1, daEmpresa: true),
    ], gerais: const []);

    expect(resultado, isEmpty);
  });

  test('Termo curto não tolera erro', () {
    final resultado = sugerirEquipamentos(
      'xk',
      const [],
      gerais: const ['Xiaomi Poco X5'],
    );

    expect(resultado, isEmpty);
  });

  test('Os mais usados da empresa vêm primeiro', () {
    final resultado = sugerirEquipamentos('note', const [
      SugestaoEquipamento(nome: 'Notebook Dell', usos: 1, daEmpresa: true),
      SugestaoEquipamento(nome: 'Notebook Lenovo', usos: 5, daEmpresa: true),
    ], gerais: const []);

    expect(_nomes(resultado), ['Notebook Lenovo', 'Notebook Dell']);
  });

  test('Não sugere o que já está escrito exatamente assim', () {
    final resultado = sugerirEquipamentos(
      'iPhone 12',
      [_iphone12],
      gerais: const ['iPhone 12 Pro'],
    );

    expect(_nomes(resultado), ['iPhone 12 Pro']);
  });

  test('Respeita o limite de sugestões', () {
    final resultado = sugerirEquipamentos(
      'note',
      const [],
      gerais: [for (var i = 1; i <= 10; i++) 'Notebook $i'],
      limite: 4,
    );

    expect(resultado, hasLength(4));
  });

  test('Campo vazio não sugere nada', () {
    expect(sugerirEquipamentos('  ', [_iphone12]), isEmpty);
  });

  test('A lista geral não está vazia e não repete modelo', () {
    final chaves = modelosComuns.map(chaveDeAparelho).toSet();

    expect(modelosComuns, isNotEmpty);
    expect(chaves, hasLength(modelosComuns.length));
  });

  test('A sugestão da empresa é lida da resposta do banco', () {
    final sugestao = SugestaoEquipamento.deJson(const {
      'equipamento': 'iPhone 12',
      'usos': 3,
    });

    expect(sugestao.nome, 'iPhone 12');
    expect(sugestao.usos, 3);
    expect(sugestao.daEmpresa, isTrue);
  });
}
