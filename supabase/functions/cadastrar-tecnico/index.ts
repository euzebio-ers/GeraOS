// Cadastro de técnico pelo administrador.
//
// 1. Confere, com o login de quem pede, se ele é administrador (a regra
//    fica no banco: organizacao_para_cadastrar_tecnico).
// 2. Cria a conta pelo Supabase Auth, que manda o e-mail de convite. Só a
//    chave service_role faz isso, e ela nunca sai do servidor.
// 3. Vincula a conta nova à empresa como técnico (vincular_tecnico).
//
// O app chama com: { nome, email, destino }, onde destino é o endereço da
// tela "Crie sua senha" (por exemplo http://localhost:3000/nova-senha).

import { createClient } from "npm:@supabase/supabase-js@2";

const cabecalhosCors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function responder(corpo: Record<string, unknown>, status = 200): Response {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: { ...cabecalhosCors, "Content-Type": "application/json" },
  });
}

const formatoEmail = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

Deno.serve(async (pedido) => {
  if (pedido.method === "OPTIONS") {
    return new Response("ok", { headers: cabecalhosCors });
  }
  if (pedido.method !== "POST") {
    return responder({ erro: "Método não permitido." }, 405);
  }

  const autorizacao = pedido.headers.get("Authorization");
  if (!autorizacao) {
    return responder({ erro: "Entre na sua conta de novo." }, 401);
  }

  let dados: { nome?: unknown; email?: unknown; destino?: unknown };
  try {
    dados = await pedido.json();
  } catch {
    return responder({ erro: "Pedido inválido." }, 400);
  }

  const nome = String(dados.nome ?? "").trim();
  const email = String(dados.email ?? "").trim().toLowerCase();
  const destino = String(dados.destino ?? "");

  if (nome.length < 2 || nome.length > 120) {
    return responder({ erro: "Informe o nome do técnico." }, 400);
  }
  if (!formatoEmail.test(email) || email.length > 254) {
    return responder({ erro: "Informe um e-mail válido." }, 400);
  }
  if (!/^https?:\/\/[^\s]+\/nova-senha$/.test(destino)) {
    return responder({ erro: "Endereço de retorno inválido." }, 400);
  }

  const url = Deno.env.get("SUPABASE_URL")!;
  const chavePublica = Deno.env.get("SUPABASE_ANON_KEY")!;
  const chaveServico = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;

  // 1. Com o login de quem pede: as regras do banco decidem.
  const comoQuemPede = createClient(url, chavePublica, {
    global: { headers: { Authorization: autorizacao } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: organizacaoId, error: erroPermissao } = await comoQuemPede
    .rpc("organizacao_para_cadastrar_tecnico");
  if (erroPermissao || !organizacaoId) {
    return responder(
      { erro: erroPermissao?.message ?? "Apenas administradores cadastram técnicos." },
      403,
    );
  }

  const servidor = createClient(url, chaveServico, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: empresa } = await servidor
    .from("organizacoes")
    .select("nome")
    .eq("id", organizacaoId)
    .single();

  // 2. A conta e o e-mail de convite. Os dados vão para o modelo do e-mail
  //    e avisam o app de que, no primeiro acesso, a pessoa cria a senha.
  const { data: convite, error: erroConvite } = await servidor.auth.admin
    .inviteUserByEmail(email, {
      redirectTo: destino,
      data: {
        nome,
        empresa: empresa?.nome ?? "",
        precisa_criar_senha: true,
      },
    });

  if (erroConvite || !convite?.user) {
    const jaExiste = erroConvite?.status === 422 ||
      /already|registered|exists/i.test(erroConvite?.message ?? "");
    return responder(
      {
        erro: jaExiste
          ? "Este e-mail já tem conta no GeraOS. Use o convite por link."
          : "Não foi possível enviar o convite. Tente de novo.",
      },
      jaExiste ? 409 : 500,
    );
  }

  // 3. O vínculo com a empresa. Se falhar, a conta criada é desfeita para
  //    não sobrar uma conta solta.
  const { error: erroVinculo } = await servidor.rpc("vincular_tecnico", {
    p_organizacao_id: organizacaoId,
    p_usuario_id: convite.user.id,
    p_nome: nome,
  });
  if (erroVinculo) {
    await servidor.auth.admin.deleteUser(convite.user.id);
    return responder({ erro: erroVinculo.message }, 400);
  }

  return responder({ ok: true, email });
});
