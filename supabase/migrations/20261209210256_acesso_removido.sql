-- Técnico desativado: o app precisa saber que a pessoa FOI removida de uma
-- empresa, para mostrar "Seu acesso foi removido" em vez da tela de criar
-- empresa. Pelo RLS ela não enxerga mais a própria linha em membros, então
-- a resposta vem desta função, que devolve só o nome da empresa.

create function public.empresa_que_removeu_acesso()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select o.nome
    from public.membros m
    join public.organizacoes o on o.id = m.organizacao_id
   where m.usuario_id = (select auth.uid())
     and not m.ativo
     and not exists (
       select 1 from public.membros a
        where a.usuario_id = (select auth.uid())
          and a.ativo
     )
   order by m.criado_em desc
   limit 1;
$$;

revoke execute on function public.empresa_que_removeu_acesso() from public, anon;
grant  execute on function public.empresa_que_removeu_acesso() to authenticated;
