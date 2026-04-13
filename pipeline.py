#!/usr/bin/env python3
"""Orquestra a carga local dos dados da ANS usando DuckDB."""

import duckdb
import csv
import os
import shutil
import zipfile
from urllib.request import urlretrieve

# ============================================================================
# Configurações
# ============================================================================
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
SQL_DIR = os.path.join(BASE_DIR, "sql")
DATA_DIR = os.path.join(BASE_DIR, "data")
RESULTS_DIR = os.path.join(BASE_DIR, "results")
DB_PATH = os.path.join(DATA_DIR, "ans_medallion.duckdb")
RAW_DIR = os.path.join(DATA_DIR, "raw")
SOURCE_URL = "https://dadosabertos.ans.gov.br/FTP/PDA/informacoes_consolidadas_de_beneficiarios-024/202508/pda-024-icb-TO-2025_08.zip"
SOURCE_ZIP = os.path.join(RAW_DIR, "pda-024-icb-TO-2025_08.zip")
SOURCE_CSV = os.path.join(RAW_DIR, "pda-024-icb-TO-2025_08.csv")

# Garantir que diretórios existem
for d in [
    RAW_DIR,
    RESULTS_DIR,
    os.path.join(DATA_DIR, "bronze"),
    os.path.join(DATA_DIR, "silver"),
    os.path.join(DATA_DIR, "gold"),
]:
    os.makedirs(d, exist_ok=True)


def log(msg: str):
    """Log simples sem timestamp."""
    print(msg)


def print_rows(columns: list, rows: list):
    """Imprime resultados SQL sem depender de pandas/numpy."""
    if not columns:
        return

    table = [columns] + [[str(value) for value in row] for row in rows]
    widths = [max(len(row[i]) for row in table) for i in range(len(columns))]

    for row in table:
        print("  ".join(value.ljust(widths[i]) for i, value in enumerate(row)))
    print()


def write_csv(filepath: str, columns: list, rows: list):
    """Exporta resultados SQL em CSV usando apenas a biblioteca padrão."""
    with open(filepath, "w", encoding="utf-8", newline="") as f:
        writer = csv.writer(f, delimiter=";")
        writer.writerow(columns)
        writer.writerows(rows)


def split_sql_statements(sql_content: str) -> list[str]:
    """Separa comandos SQL simples, ignorando linhas em branco e comentários."""
    statements = []
    current = []
    for line in sql_content.splitlines():
        stripped = line.strip()
        if not stripped or stripped.startswith("--"):
            continue
        current.append(line)
        if stripped.endswith(";"):
            statements.append("\n".join(current))
            current = []

    if current:
        statements.append("\n".join(current))

    return statements


def execute_sql_file(con: duckdb.DuckDBPyConnection, filepath: str) -> list:
    """Executa um arquivo SQL e retorna os resultados das queries."""
    log(f"Executando: {os.path.basename(filepath)}")

    with open(filepath, "r", encoding="utf-8") as f:
        sql_content = f.read()

    statements = split_sql_statements(sql_content)
    results = []
    for index, stmt in enumerate(statements, start=1):
        stmt = stmt.strip()
        if not stmt:
            continue
        try:
            result = con.execute(stmt)
            if stmt.upper().startswith("SELECT"):
                columns = [col[0] for col in result.description]
                rows = result.fetchall()
                results.append((columns, rows))
                print_rows(columns, rows)
        except Exception as exc:
            raise RuntimeError(
                f"Erro ao executar {os.path.basename(filepath)} "
                f"(comando {index}): {exc}"
            ) from exc

    return results


def export_query_results(results: list[tuple[list, list]]):
    """Grava os resultados das consultas analíticas em CSV."""
    output_files = [
        "consulta_a_top5_operadoras.csv",
        "consulta_b_faixa_etaria.csv",
        "consulta_c_beneficiarios_municipio.csv",
    ]

    if len(results) != len(output_files):
        raise ValueError(
            "Quantidade inesperada de resultados em 04_consultas_solicitadas.sql"
        )

    for (columns, rows), filename in zip(results, output_files):
        write_csv(os.path.join(RESULTS_DIR, filename), columns, rows)


def download_source_file():
    """Baixa e extrai o arquivo fonte da ANS quando o CSV ainda não existe."""
    if os.path.exists(SOURCE_CSV):
        log(f"Arquivo fonte encontrado: {os.path.relpath(SOURCE_CSV, BASE_DIR)}")
        return

    if not os.path.exists(SOURCE_ZIP):
        log(f"Baixando arquivo fonte da ANS: {SOURCE_URL}")
        urlretrieve(SOURCE_URL, SOURCE_ZIP)
        log(f"Download concluído: {os.path.relpath(SOURCE_ZIP, BASE_DIR)}")
    else:
        log(f"ZIP fonte encontrado: {os.path.relpath(SOURCE_ZIP, BASE_DIR)}")

    log(f"Extraindo CSV para: {os.path.relpath(RAW_DIR, BASE_DIR)}")
    with zipfile.ZipFile(SOURCE_ZIP, "r") as zip_ref:
        zip_ref.extractall(RAW_DIR)

    if not os.path.exists(SOURCE_CSV):
        raise FileNotFoundError(
            f"CSV esperado não encontrado após extração: {SOURCE_CSV}"
        )


def run_pipeline():
    """Executa o pipeline completo."""
    log("=" * 70)
    log("Pipeline de dados ANS")
    log("=" * 70)

    download_source_file()

    # Remover banco anterior se existir
    if os.path.exists(DB_PATH):
        os.remove(DB_PATH)

    # Limpar artefatos gerados em execuções anteriores
    for layer in ["bronze", "silver", "gold"]:
        layer_dir = os.path.join(DATA_DIR, layer)
        for entry in os.listdir(layer_dir):
            entry_path = os.path.join(layer_dir, entry)
            if os.path.isdir(entry_path):
                shutil.rmtree(entry_path)
            elif entry.endswith(".parquet"):
                os.remove(entry_path)

    # Conectar ao DuckDB (cria novo banco se não existir)
    con = duckdb.connect(DB_PATH)

    # Definir diretório de trabalho
    os.chdir(BASE_DIR)

    log("")
    log("[1/4] Bronze")
    execute_sql_file(con, os.path.join(SQL_DIR, "01_bronze.sql"))

    # Exportar Bronze para Parquet (preservando raw)
    con.execute("""
        COPY bronze.beneficiarios_raw TO 'data/bronze/beneficiarios_raw.parquet' 
        (FORMAT PARQUET, COMPRESSION ZSTD)
    """)
    log("Bronze exportado para Parquet: data/bronze/beneficiarios_raw.parquet")

    log("")
    log("[2/4] Silver")
    execute_sql_file(con, os.path.join(SQL_DIR, "02_silver.sql"))

    log("")
    log("[3/4] Gold")
    execute_sql_file(con, os.path.join(SQL_DIR, "03_gold.sql"))

    log("")
    log("[4/4] Consultas Solicitadas")
    results = execute_sql_file(con, os.path.join(SQL_DIR, "04_consultas_solicitadas.sql"))
    export_query_results(results)

    log("")
    log("=" * 70)
    log("Resumo")
    log("=" * 70)

    # Verificar arquivos gerados
    for layer in ["bronze", "silver", "gold"]:
        layer_dir = os.path.join(DATA_DIR, layer)
        for entry in sorted(os.listdir(layer_dir)):
            if entry.startswith("."):
                continue
            entry_path = os.path.join(layer_dir, entry)
            if os.path.isfile(entry_path):
                size_mb = os.path.getsize(entry_path) / (1024 * 1024)
                log(f"  {layer}/{entry}: {size_mb:.2f} MB")
            elif os.path.isdir(entry_path):
                total = sum(
                    os.path.getsize(os.path.join(root, f))
                    for root, _, files in os.walk(entry_path)
                    for f in files
                )
                size_mb = total / (1024 * 1024)
                log(f"  {layer}/{entry}/ (particionado): {size_mb:.2f} MB")

    log("")
    log("Resultados das consultas salvos em:")
    for f in os.listdir(RESULTS_DIR):
        if f.startswith("."):
            continue
        log(f"  results/{f}")

    log("")
    log("Pipeline executado com sucesso!")

    # Fechar conexão
    con.close()


if __name__ == "__main__":
    run_pipeline()
