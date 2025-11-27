import os
from redshift_connector import connect
import pandas as pd
import numpy as np
import re

# Dados baseado no artigo

df_artigo = pd.read_parquet('../01-data/02-trusted/tbl_jogo_responsavel_202510300802.parquet')

# Dados de Ludopatia Betnacional

ludopatia_bn = pd.read_csv('../01-data/02-trusted/cpfs_padronizados.csv').assign(flag_autoexclusao_ludopatia = 1).rename(columns = {'CPF_padronizado': 'cpf'})

ludopatia_bn['cpf'] = ludopatia_bn['cpf'].astype(str).str.pad(width = 11, side = 'left', fillchar = '0')

# Juntando os dados

df_artigo_enriched = df_artigo\
    .merge(ludopatia_bn, on = 'cpf', how = 'left')

df_artigo_enriched['flag_autoexclusao_ludopatia'] = np.where(df_artigo_enriched['flag_autoexclusao_ludopatia'].isna(), 0, 1)

df_artigo_enriched['flag_autoexclusao_ludopatia'].value_counts()

# Separando a amostra de CPFs com o mesmo número dos targets

dates_and_count_to_sample = df_artigo_enriched\
    .query('flag_autoexclusao_ludopatia == 1')['first_day_31d']\
    .value_counts()\
    .reset_index()\
    .rename(columns = {'first_day_31d': 'date', 'count': 'n_to_sample'})

# Fazer o sampling matched por data
sampled_control = []

for _, row in dates_and_count_to_sample.iterrows():
    date = row['date']
    n_needed = row['n_to_sample']
    
    # Filtra clientes com flag=0 nessa data específica
    candidates = df_artigo_enriched.query(
        f'flag_autoexclusao_ludopatia == 0 and first_day_31d == @date'
    )
    
    # Amostra aleatoriamente o número necessário
    if len(candidates) >= n_needed:
        sampled = candidates.sample(n=n_needed, random_state=42)
        sampled_control.append(sampled)
    else:
        print(f"AVISO: Data {date} tem apenas {len(candidates)} clientes disponíveis, mas precisa de {n_needed}")
        sampled_control.append(candidates)  # Pega todos disponíveis

# Concatena todas as amostras
df_control_sample = pd.concat(sampled_control, ignore_index=True)

print(f"\nTotal de clientes amostrados (flag=0): {len(df_control_sample)}")
print(f"\nDistribuição por data:")
print(df_control_sample['first_day_31d'].value_counts().sort_index())

# Validação: comparar distribuições
print("\n=== VALIDAÇÃO DO MATCHING ===")
df_treatment = df_artigo_enriched.query('flag_autoexclusao_ludopatia == 1')

comparison = pd.DataFrame({
    'treatment_count': df_treatment['first_day_31d'].value_counts().sort_index(),
    'control_count': df_control_sample['first_day_31d'].value_counts().sort_index()
}).fillna(0).astype(int)

comparison['diferenca'] = comparison['treatment_count'] - comparison['control_count']
print(comparison)
print(f"\nDiferença total: {comparison['diferenca'].abs().sum()} clientes")


df_all = pd.concat(
    [df_treatment, 
    df_control_sample]
    , axis = 0, ignore_index = True)

df_all['cpf'] = df_all['cpf'].astype(str).str.replace('.0', '', regex=False).str[:11].str.pad(width=11, side='left', fillchar='0')


df_all.to_csv('../01-data/02-trusted/amostra_para_modelo_jogo_responsavel.csv', index=False)

df_all['flag_autoexclusao_ludopatia'].value_counts()