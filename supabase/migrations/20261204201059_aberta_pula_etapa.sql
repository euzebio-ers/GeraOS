-- RN007: uma OS aberta pode ir direto para "aguardando aprovação" ou "em
-- andamento". "Em análise" continua existindo, mas deixa de ser obrigatória.
-- Só a lista de transições muda; os dados e as permissões ficam como estão.
create or replace function public.transicao_status_valida(p_de public.status_os, p_para public.status_os)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select (p_de::text || '>' || p_para::text) in (
    'aberta>em_analise',            'aberta>aguardando_aprovacao',
    'aberta>em_andamento',          'aberta>cancelada',
    'em_analise>aguardando_aprovacao', 'em_analise>em_andamento', 'em_analise>cancelada',
    'aguardando_aprovacao>em_andamento', 'aguardando_aprovacao>cancelada',
    'em_andamento>pronta',          'em_andamento>cancelada',
    'pronta>entregue'
  );
$$;
