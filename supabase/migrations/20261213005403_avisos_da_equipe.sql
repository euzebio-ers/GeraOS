-- Avisos para a equipe: o que o cliente respondeu ou assinou pelo link.
-- Cada pessoa tem o próprio "visto até": o que chegou depois disso é novo.

alter table public.membros
  add column avisos_vistos_em timestamptz not null default now();

-- ===== 1. Os avisos da empresa, do mais novo para o mais antigo =====
-- Só o que veio pelo link: o que foi assinado no balcão, a equipe já viu.
create function public.listar_avisos(p_limite integer default 30)
returns table (
  os_id       uuid,
  numero      integer,
  cliente     text,
  equipamento text,
  momento     public.momento_assinatura,
  aprovado    boolean,
  observacao  text,
  assinado_em timestamptz,
  novo        boolean
)
language sql
stable
security invoker
set search_path = ''
as $$
  select a.os_id,
         o.numero,
         c.nome,
         o.equipamento,
         a.momento,
         a.aprovado,
         a.observacao,
         a.assinado_em,
         a.assinado_em > coalesce(m.avisos_vistos_em, '-infinity')
    from public.assinaturas_os a
    join public.ordens_servico o
      on o.id = a.os_id
     and o.organizacao_id = a.organizacao_id
    join public.clientes c
      on c.id = o.cliente_id
     and c.organizacao_id = o.organizacao_id
    left join public.membros m
      on m.usuario_id = (select auth.uid())
     and m.organizacao_id = a.organizacao_id
   where a.origem = 'link'
     and a.organizacao_id = public.organizacao_do_usuario()
   order by a.assinado_em desc
   limit least(greatest(coalesce(p_limite, 30), 1), 100);
$$;

-- ===== 2. Marca tudo o que chegou até agora como visto =====
create function public.marcar_avisos_vistos()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.membros
     set avisos_vistos_em = now()
   where usuario_id = (select auth.uid())
     and organizacao_id = public.organizacao_do_usuario();

  if not found then
    raise exception 'Usuário sem empresa' using errcode = '42501';
  end if;
end;
$$;

revoke execute on function public.listar_avisos(integer) from public, anon;
revoke execute on function public.marcar_avisos_vistos() from public, anon;

grant execute on function public.listar_avisos(integer) to authenticated;
grant execute on function public.marcar_avisos_vistos() to authenticated;
