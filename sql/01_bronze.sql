-- Criar schema para a camada Bronze
CREATE SCHEMA IF NOT EXISTS bronze;

-- ----------------------------------------------------------------------------
-- Tabela: bronze.beneficiarios_raw
-- Ingestão bruta do CSV da ANS preservando a estrutura original
-- ----------------------------------------------------------------------------
DROP TABLE IF EXISTS bronze.beneficiarios_raw;

CREATE TABLE bronze.beneficiarios_raw AS
SELECT *
FROM read_csv_auto(
    'data/raw/pda-024-icb-TO-2025_08.csv',
    delim = ';',
    header = true,
    quote = '"',
    all_varchar = true  -- Preserva todos os campos como texto (raw)
);

-- Adicionar metadados de ingestão
ALTER TABLE bronze.beneficiarios_raw ADD COLUMN IF NOT EXISTS _ingestion_timestamp TIMESTAMP DEFAULT current_timestamp;
ALTER TABLE bronze.beneficiarios_raw ADD COLUMN IF NOT EXISTS _source_file VARCHAR DEFAULT 'pda-024-icb-TO-2025_08.csv';

-- Validação: contagem de registros ingeridos
SELECT 
    'BRONZE LAYER - Validação de Ingestão' AS etapa,
    COUNT(*) AS total_registros,
    COUNT(DISTINCT ID_CMPT_MOVEL) AS periodos_distintos,
    COUNT(DISTINCT CD_OPERADORA) AS operadoras_distintas,
    COUNT(DISTINCT NM_MUNICIPIO) AS municipios_distintos
FROM bronze.beneficiarios_raw;
