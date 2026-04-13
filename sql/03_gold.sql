-- Criar schema para a camada Gold
CREATE SCHEMA IF NOT EXISTS gold;

-- ----------------------------------------------------------------------------
-- Base temporária: reduz a largura lida nas agregações da camada Gold
-- ----------------------------------------------------------------------------
CREATE OR REPLACE TEMP TABLE gold_base AS
SELECT
    cd_operadora,
    nm_razao_social,
    nr_cnpj_masked,
    modalidade_operadora,
    cd_municipio,
    nm_municipio,
    sg_uf,
    cd_plano,
    de_faixa_etaria,
    de_segmentacao_plano,
    de_abrg_geografica_plano,
    cobertura_assist_plan,
    de_contratacao_plano,
    qt_beneficiario_ativo,
    qt_beneficiario_aderido,
    qt_beneficiario_cancelado
FROM silver.beneficiarios;

CREATE OR REPLACE TEMP TABLE gold_totais AS
SELECT
    SUM(qt_beneficiario_ativo) AS total_beneficiarios_ativos
FROM gold_base;

-- ----------------------------------------------------------------------------
-- Tabela 1: gold.agg_operadoras
-- Agregação por operadora com métricas consolidadas
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS gold.agg_operadoras;

CREATE TABLE gold.agg_operadoras AS
SELECT
    cd_operadora,
    nm_razao_social,
    nr_cnpj_masked,
    modalidade_operadora,
    COUNT(DISTINCT nm_municipio)       AS qtd_municipios_atuacao,
    COUNT(DISTINCT cd_plano)           AS qtd_planos_oferecidos,
    SUM(qt_beneficiario_ativo)         AS total_beneficiarios_ativos,
    SUM(qt_beneficiario_aderido)       AS total_beneficiarios_aderidos,
    SUM(qt_beneficiario_cancelado)     AS total_beneficiarios_cancelados,
    ROUND(
        SUM(qt_beneficiario_cancelado) * 100.0 / 
        NULLIF(SUM(qt_beneficiario_ativo) + SUM(qt_beneficiario_cancelado), 0), 
        2
    ) AS taxa_cancelamento_pct
FROM gold_base
GROUP BY 
    cd_operadora, 
    nm_razao_social, 
    nr_cnpj_masked, 
    modalidade_operadora;

-- Exportar para Parquet particionado por modalidade_operadora
COPY gold.agg_operadoras TO 'data/gold/agg_operadoras'
(FORMAT PARQUET, COMPRESSION ZSTD, PARTITION_BY (modalidade_operadora), OVERWRITE_OR_IGNORE true);

-- ----------------------------------------------------------------------------
-- Tabela 2: gold.agg_faixa_etaria
-- Agregação por faixa etária
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS gold.agg_faixa_etaria;

CREATE TABLE gold.agg_faixa_etaria AS
SELECT
    agg.de_faixa_etaria,
    agg.qtd_operadoras,
    agg.qtd_municipios,
    agg.total_beneficiarios_ativos,
    agg.total_beneficiarios_aderidos,
    agg.total_beneficiarios_cancelados,
    ROUND(
        agg.total_beneficiarios_ativos * 100.0 / NULLIF(t.total_beneficiarios_ativos, 0),
        2
    ) AS pct_do_total
FROM (
    SELECT
        de_faixa_etaria,
        COUNT(DISTINCT cd_operadora) AS qtd_operadoras,
        COUNT(DISTINCT nm_municipio) AS qtd_municipios,
        SUM(qt_beneficiario_ativo) AS total_beneficiarios_ativos,
        SUM(qt_beneficiario_aderido) AS total_beneficiarios_aderidos,
        SUM(qt_beneficiario_cancelado) AS total_beneficiarios_cancelados
    FROM gold_base
    GROUP BY de_faixa_etaria
) AS agg
CROSS JOIN gold_totais AS t;

-- Exportar para Parquet (tabela pequena - arquivo único)
COPY gold.agg_faixa_etaria TO 'data/gold/agg_faixa_etaria.parquet' (FORMAT PARQUET, COMPRESSION ZSTD);

-- ----------------------------------------------------------------------------
-- Tabela 3: gold.agg_municipio
-- Agregação por município
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS gold.agg_municipio;

CREATE TABLE gold.agg_municipio AS
SELECT
    agg.cd_municipio,
    agg.nm_municipio,
    agg.sg_uf,
    agg.qtd_operadoras_atuantes,
    agg.qtd_planos_disponiveis,
    agg.qtd_segmentos,
    agg.total_beneficiarios_ativos,
    agg.total_beneficiarios_aderidos,
    agg.total_beneficiarios_cancelados,
    ROUND(
        agg.total_beneficiarios_ativos * 100.0 / NULLIF(t.total_beneficiarios_ativos, 0),
        2
    ) AS pct_do_total
FROM (
    SELECT
        cd_municipio,
        nm_municipio,
        sg_uf,
        COUNT(DISTINCT cd_operadora) AS qtd_operadoras_atuantes,
        COUNT(DISTINCT cd_plano) AS qtd_planos_disponiveis,
        COUNT(DISTINCT de_segmentacao_plano) AS qtd_segmentos,
        SUM(qt_beneficiario_ativo) AS total_beneficiarios_ativos,
        SUM(qt_beneficiario_aderido) AS total_beneficiarios_aderidos,
        SUM(qt_beneficiario_cancelado) AS total_beneficiarios_cancelados
    FROM gold_base
    GROUP BY
        cd_municipio,
        nm_municipio,
        sg_uf
) AS agg
CROSS JOIN gold_totais AS t;

-- Exportar para Parquet particionado por sg_uf
COPY gold.agg_municipio TO 'data/gold/agg_municipio'
(FORMAT PARQUET, COMPRESSION ZSTD, PARTITION_BY (sg_uf), OVERWRITE_OR_IGNORE true);

-- ----------------------------------------------------------------------------
-- Tabela 4: gold.agg_segmento_abrangencia
-- Agregação por segmento e abrangência do plano
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS gold.agg_segmento_abrangencia;

CREATE TABLE gold.agg_segmento_abrangencia AS
SELECT
    agg.de_segmentacao_plano,
    agg.de_abrg_geografica_plano,
    agg.cobertura_assist_plan,
    agg.de_contratacao_plano,
    agg.qtd_operadoras,
    agg.total_beneficiarios_ativos,
    ROUND(
        agg.total_beneficiarios_ativos * 100.0 / NULLIF(t.total_beneficiarios_ativos, 0),
        2
    ) AS pct_do_total
FROM (
    SELECT
        de_segmentacao_plano,
        de_abrg_geografica_plano,
        cobertura_assist_plan,
        de_contratacao_plano,
        COUNT(DISTINCT cd_operadora) AS qtd_operadoras,
        SUM(qt_beneficiario_ativo) AS total_beneficiarios_ativos
    FROM gold_base
    GROUP BY
        de_segmentacao_plano,
        de_abrg_geografica_plano,
        cobertura_assist_plan,
        de_contratacao_plano
) AS agg
CROSS JOIN gold_totais AS t;

-- Exportar para Parquet particionado por de_segmentacao_plano
COPY gold.agg_segmento_abrangencia TO 'data/gold/agg_segmento_abrangencia'
(FORMAT PARQUET, COMPRESSION ZSTD, PARTITION_BY (de_segmentacao_plano), OVERWRITE_OR_IGNORE true);

-- Validação: resumo da camada Gold
SELECT 'GOLD LAYER - Tabelas Criadas' AS etapa;
SELECT 'gold.agg_operadoras' AS tabela, COUNT(*) AS registros FROM gold.agg_operadoras
UNION ALL
SELECT 'gold.agg_faixa_etaria', COUNT(*) FROM gold.agg_faixa_etaria
UNION ALL
SELECT 'gold.agg_municipio', COUNT(*) FROM gold.agg_municipio
UNION ALL
SELECT 'gold.agg_segmento_abrangencia', COUNT(*) FROM gold.agg_segmento_abrangencia
ORDER BY tabela;
