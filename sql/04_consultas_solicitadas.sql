-- Consulta A: Top 5 operadoras por beneficiários ativos
SELECT
    cd_operadora,
    nm_razao_social,
    nr_cnpj_masked,
    modalidade_operadora,
    qtd_municipios_atuacao,
    qtd_planos_oferecidos,
    total_beneficiarios_ativos,
    taxa_cancelamento_pct
FROM gold.agg_operadoras
ORDER BY
    total_beneficiarios_ativos DESC,
    cd_operadora
LIMIT 5;

-- Consulta B: Faixa etária com mais beneficiários
SELECT
    de_faixa_etaria,
    total_beneficiarios_ativos,
    pct_do_total,
    qtd_operadoras,
    qtd_municipios
FROM gold.agg_faixa_etaria
ORDER BY
    total_beneficiarios_ativos DESC,
    de_faixa_etaria
LIMIT 1;

-- Consulta C: Beneficiários por município
SELECT
    cd_municipio,
    nm_municipio,
    sg_uf,
    qtd_operadoras_atuantes,
    total_beneficiarios_ativos,
    pct_do_total
FROM gold.agg_municipio
ORDER BY
    total_beneficiarios_ativos DESC,
    nm_municipio;
