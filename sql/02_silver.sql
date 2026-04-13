-- Criar schema para a camada Silver
CREATE SCHEMA IF NOT EXISTS silver;

-- ----------------------------------------------------------------------------
-- Tabela: silver.beneficiarios
-- Dados refinados com tipagem correta e mascaramento
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS silver.beneficiarios;

CREATE TABLE silver.beneficiarios AS
WITH cleaned AS (
    SELECT
        REPLACE(ID_CMPT_MOVEL, '"', '')                AS id_cmpt_movel,
        REPLACE(CD_OPERADORA, '"', '')                 AS cd_operadora,
        TRIM(REPLACE(NM_RAZAO_SOCIAL, '"', ''))        AS nm_razao_social,
        REPLACE(REPLACE(NR_CNPJ, '"', ''), '.', '')    AS nr_cnpj,
        TRIM(REPLACE(MODALIDADE_OPERADORA, '"', ''))   AS modalidade_operadora,
        TRIM(REPLACE(SG_UF, '"', ''))                  AS sg_uf,
        REPLACE(CD_MUNICIPIO, '"', '')                 AS cd_municipio,
        TRIM(REPLACE(NM_MUNICIPIO, '"', ''))           AS nm_municipio,
        TRIM(REPLACE(TP_SEXO, '"', ''))                AS tp_sexo,
        TRIM(REPLACE(DE_FAIXA_ETARIA, '"', ''))        AS de_faixa_etaria,
        TRIM(REPLACE(DE_FAIXA_ETARIA_REAJ, '"', ''))   AS de_faixa_etaria_reaj,
        TRIM(REPLACE(CD_PLANO, '"', ''))               AS cd_plano,
        TRIM(REPLACE(TP_VIGENCIA_PLANO, '"', ''))      AS tp_vigencia_plano,
        TRIM(REPLACE(DE_CONTRATACAO_PLANO, '"', ''))   AS de_contratacao_plano,
        TRIM(REPLACE(DE_SEGMENTACAO_PLANO, '"', ''))   AS de_segmentacao_plano,
        TRIM(REPLACE(DE_ABRG_GEOGRAFICA_PLANO, '"', '')) AS de_abrg_geografica_plano,
        TRIM(REPLACE(COBERTURA_ASSIST_PLAN, '"', ''))  AS cobertura_assist_plan,
        TRIM(REPLACE(TIPO_VINCULO, '"', ''))           AS tipo_vinculo,
        REPLACE(QT_BENEFICIARIO_ATIVO, '"', '')        AS qt_beneficiario_ativo,
        REPLACE(QT_BENEFICIARIO_ADERIDO, '"', '')      AS qt_beneficiario_aderido,
        REPLACE(QT_BENEFICIARIO_CANCELADO, '"', '')    AS qt_beneficiario_cancelado,
        REPLACE(DT_CARGA, '"', '')                     AS dt_carga
    FROM bronze.beneficiarios_raw
)
SELECT
    -- Período de competência
    CAST(id_cmpt_movel AS VARCHAR) AS competencia,
    
    -- Dados da operadora
    CAST(cd_operadora AS INTEGER) AS cd_operadora,
    nm_razao_social,
    
    -- Mascaramento do CNPJ: exibe apenas os 4 primeiros e 2 últimos dígitos
    CONCAT(LEFT(nr_cnpj, 4), '********', RIGHT(nr_cnpj, 2)) AS nr_cnpj_masked,
    
    modalidade_operadora,
    
    -- Localização
    sg_uf,
    CAST(cd_municipio AS INTEGER) AS cd_municipio,
    nm_municipio,
    
    -- Dados do beneficiário
    tp_sexo,
    de_faixa_etaria,
    de_faixa_etaria_reaj,
    
    -- Dados do plano
    cd_plano,
    tp_vigencia_plano,
    de_contratacao_plano,
    de_segmentacao_plano,
    de_abrg_geografica_plano,
    cobertura_assist_plan,
    tipo_vinculo,
    
    -- Quantitativos (conversão para inteiro)
    CAST(qt_beneficiario_ativo AS INTEGER) AS qt_beneficiario_ativo,
    CAST(qt_beneficiario_aderido AS INTEGER) AS qt_beneficiario_aderido,
    CAST(qt_beneficiario_cancelado AS INTEGER) AS qt_beneficiario_cancelado,
    
    -- Data de carga (conversão para DATE)
    CAST(dt_carga AS DATE) AS dt_carga
FROM cleaned;

-- Exportar para formato Parquet (formato colunar otimizado)
COPY silver.beneficiarios TO 'data/silver/beneficiarios.parquet' (FORMAT PARQUET, COMPRESSION ZSTD);

-- Validação: estatísticas da camada Silver
SELECT 
    'SILVER LAYER - Validação de Refinamento' AS etapa,
    COUNT(*) AS total_registros,
    SUM(qt_beneficiario_ativo) AS total_beneficiarios_ativos,
    SUM(qt_beneficiario_aderido) AS total_beneficiarios_aderidos,
    SUM(qt_beneficiario_cancelado) AS total_beneficiarios_cancelados,
    COUNT(DISTINCT cd_operadora) AS operadoras_distintas,
    COUNT(DISTINCT nm_municipio) AS municipios_distintos,
    COUNT(DISTINCT de_faixa_etaria) AS faixas_etarias_distintas,
    MIN(dt_carga) AS dt_carga_min,
    MAX(dt_carga) AS dt_carga_max
FROM silver.beneficiarios;
