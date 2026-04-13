# Case Técnico - Engenheiro de Dados

Pipeline local em DuckDB para carregar, tratar e agregar a base de beneficiários da ANS referente ao Tocantins na competência `2025/08`.

## O que o projeto faz

O fluxo é dividido em quatro arquivos SQL:

- `01_bronze.sql`: leitura do CSV bruto e criação da tabela `bronze.beneficiarios_raw`
- `02_silver.sql`: limpeza dos campos, conversão de tipos e exportação da camada tratada
- `03_gold.sql`: geração das agregações analíticas
- `04_consultas_solicitadas.sql`: consultas finais exportadas em CSV

O `pipeline.py` cuida só da orquestração: garante diretórios, baixa o arquivo da ANS quando necessário, recria o banco local e executa os SQLs na ordem correta.

## Estrutura

```text
case_engenheiro_dados/
├── README.md
├── requirements.txt
├── pipeline.py
├── sql/
│   ├── 01_bronze.sql
│   ├── 02_silver.sql
│   ├── 03_gold.sql
│   └── 04_consultas_solicitadas.sql
├── data/
│   ├── raw/
│   ├── bronze/
│   ├── silver/
│   ├── gold/
│   └── ans_medallion.duckdb
└── results/
```

## Como executar

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
python3 pipeline.py
```

## Saídas geradas

Depois da execução, o projeto gera:

- banco local em `data/ans_medallion.duckdb`
- Parquet bruto em `data/bronze/beneficiarios_raw.parquet`
- Parquet tratado em `data/silver/beneficiarios.parquet`
- agregações da camada Gold em `data/gold/`
- resultados das consultas em `results/`

Os CSVs exportados são:

- `results/consulta_a_top5_operadoras.csv`
- `results/consulta_b_faixa_etaria.csv`
- `results/consulta_c_beneficiarios_municipio.csv`

## Fonte dos dados

ANS - Informações Consolidadas de Beneficiários - Tocantins (`2025/08`)

https://dadosabertos.ans.gov.br/FTP/PDA/informacoes_consolidadas_de_beneficiarios-024/202508/pda-024-icb-TO-2025_08.zip
